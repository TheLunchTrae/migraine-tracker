import MigraineTrackerCore
import Observation
import UIKit

@MainActor
@Observable
final class MigraineStore {
  enum Failure: Error {
    case logIsNotOpen
  }

  /// What became of something said to Siri.
  enum Outcome: Equatable {
    case added(AddedEntry)
    /// Kept until the app opens, which then asks about a name that wasn't matched.
    case waiting
    case noMigraineToEnd
  }

  /// Nil until the saved log has been read, so nothing can be saved over a log that couldn't be.
  private(set) var log: MigraineLog?
  private(set) var readError: (any Error)?
  /// The waiting entries that need the person, in the order to ask about them.
  private(set) var problems: [SpokenEntry.Problem] = []
  private let file: MigraineLogFile?
  private let waitingEntries: WaitingEntries?
  private let isProtectedDataAvailable: @MainActor () -> Bool
  private let reloadWidgets: () -> Void

  init(
    file: MigraineLogFile?,
    isProtectedDataAvailable: @escaping @MainActor () -> Bool = {
      UIApplication.shared.isProtectedDataAvailable
    },
    reloadWidgets: @escaping () -> Void = {}
  ) {
    self.file = file
    waitingEntries = file.map(WaitingEntries.init(beside:))
    self.isProtectedDataAvailable = isProtectedDataAvailable
    self.reloadWidgets = reloadWidgets
  }

  /// Adds the waiting entries to the log. Reloads the widgets too, which may have failed to read the
  /// log or be in another time zone.
  func read() {
    defer { reloadWidgets() }
    do {
      guard let file else { throw Failure.logIsNotOpen }
      log = addWaitingEntries(to: try file.read(), in: file)
      readError = nil
    } catch {
      log = nil
      problems = []
      readError = error
    }
  }

  /// Keeps the change only if it was saved.
  @discardableResult
  func change<Result>(_ change: (inout MigraineLog) -> Result) throws -> Result {
    guard let file, var changed = log else { throw Failure.logIsNotOpen }
    let result = change(&changed)
    try file.write(changed)
    log = changed
    reloadWidgets()
    return result
  }

  /// The log with any waiting entries added, or nil while the phone is locked, even if the log is
  /// still in memory. Siri must not repeat anything from it then.
  func readableLog() -> MigraineLog? {
    guard isProtectedDataAvailable() else { return nil }
    if log == nil || waitingEntries?.isEmpty == false { read() }
    return log
  }

  /// Logs something said to Siri now, or keeps it for later when the log can't be read or saved.
  /// Throws only when neither worked.
  func add(_ entry: SpokenEntry) throws -> Outcome {
    guard var changed = readableLog() else { return try wait(entry) }
    if mayBelongToWaitingMigraine(entry) {
      let outcome = try wait(entry)
      read()
      return outcome
    }
    let added: AddedEntry
    do {
      added = try changed.add(entry)
    } catch {
      // A waiting migraine may be the one to end.
      if error.reason == .noMigraineToEnd, waitingEntries?.isEmpty != false {
        return .noMigraineToEnd
      }
      let outcome = try wait(entry)
      read()
      return outcome
    }
    do {
      try change { $0 = changed }
    } catch {
      return try wait(entry)
    }
    try? stopWaiting(for: entry.id)
    return .added(added)
  }

  /// Logs the entry with one of the items its name could mean.
  func useItem(_ id: ItemID, for problem: SpokenEntry.Problem) throws {
    guard let item = problem.item else { return }
    try answer(problem.entry.replacing(item, with: id))
  }

  /// Adds the unknown name to the person's causes or medications, then logs the entry with it.
  func addItem(for problem: SpokenEntry.Problem) throws {
    guard case .unknownName(let item, let kind) = problem.reason,
      let id = try change({ $0.addItem(named: item.name, to: kind) })
    else { return }
    try useItem(id, for: problem)
  }

  /// Logs a migraine without the cause. Any other entry is discarded.
  func leaveOut(_ problem: SpokenEntry.Problem) throws {
    if let item = problem.item, let entry = problem.entry.leavingOut(item) {
      try answer(entry)
    } else {
      try stopWaiting(for: problem.id)
    }
  }

  private func answer(_ entry: SpokenEntry) throws {
    _ = try wait(entry)
    read()
  }

  /// Whether an ending or a medication could be for a migraine that isn't in the log yet.
  private func mayBelongToWaitingMigraine(_ entry: SpokenEntry) -> Bool {
    if case .migraine = entry.kind { return false }
    return waitingEntries?.read().contains {
      if case .migraine = $0.kind { $0.time <= entry.time } else { false }
    } == true
  }

  private func wait(_ entry: SpokenEntry) throws -> Outcome {
    guard let waitingEntries else { throw Failure.logIsNotOpen }
    try waitingEntries.write(entry)
    return .waiting
  }

  private func stopWaiting(for id: SpokenEntry.ID) throws {
    try waitingEntries?.remove(id)
    problems.removeAll { $0.id == id }
  }

  /// Returns the log as it was, with every entry still waiting, when it can't be saved.
  private func addWaitingEntries(
    to saved: MigraineLog, in file: MigraineLogFile
  ) -> MigraineLog {
    guard let waitingEntries else { return saved }
    var changed = saved
    let result = changed.add(waiting: waitingEntries.read())
    problems = result.problems
    guard !result.addedIDs.isEmpty else { return saved }
    do {
      if changed != saved { try file.write(changed) }
    } catch {
      return saved
    }
    for id in result.addedIDs { try? waitingEntries.remove(id) }
    return changed
  }
}
