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
    /// Kept until the app can open the log.
    case waiting
    /// Nothing was saved. `useItem`, `addItem` and `leaveOut` carry on with the answer.
    case needsAnswer(SpokenEntry.Problem)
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
  private let updateSiriNames: () -> Void

  /// `updateSiriNames` is called when the causes or medications to suggest have changed.
  init(
    file: MigraineLogFile?,
    isProtectedDataAvailable: @escaping @MainActor () -> Bool = {
      UIApplication.shared.isProtectedDataAvailable
    },
    reloadWidgets: @escaping () -> Void = {}, updateSiriNames: @escaping () -> Void = {}
  ) {
    self.file = file
    waitingEntries = file.map(WaitingEntries.init(beside:))
    self.isProtectedDataAvailable = isProtectedDataAvailable
    self.reloadWidgets = reloadWidgets
    self.updateSiriNames = updateSiriNames
  }

  /// Adds the waiting entries to the log. Reloads the widgets too, which may have failed to read the
  /// log or be in another time zone.
  func read() {
    defer { reloadWidgets() }
    do {
      guard let file else { throw Failure.logIsNotOpen }
      keep(addWaitingEntries(to: try file.read(), in: file))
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
    keep(changed)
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
  /// Throws only when neither worked. Adding an entry with the same ID again fills in its pain.
  func add(_ entry: SpokenEntry) throws -> Outcome {
    guard var changed = readableLog() else { return try wait(entry) }
    let added: AddedEntry
    do {
      added = try changed.add(entry)
    } catch {
      let mayEndWaitingMigraine =
        error.reason == .noMigraineToEnd && waitingEntries?.isEmpty == false
      guard waitingEntries?.contains(entry.id) == true || mayEndWaitingMigraine else {
        return .needsAnswer(error)
      }
      return try wait(entry)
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
  @discardableResult
  func useItem(_ id: ItemID, for problem: SpokenEntry.Problem) throws -> Outcome {
    switch problem.reason {
    case .unknownName(let item, _), .severalMatches(let item, _, _):
      try answer(latestEntry(problem).replacing(item, with: id))
    case .noMigraineToEnd:
      .needsAnswer(problem)
    }
  }

  /// Adds the unknown name to the person's causes or medications, then logs the entry with it.
  @discardableResult
  func addItem(for problem: SpokenEntry.Problem) throws -> Outcome {
    guard case .unknownName(let item, let kind) = problem.reason,
      let id = try change({ $0.addItem(named: item.name, to: kind) })
    else { return .needsAnswer(problem) }
    return try useItem(id, for: problem)
  }

  /// Logs a migraine without the cause. Returns nil for any other entry, which is discarded.
  @discardableResult
  func leaveOut(_ problem: SpokenEntry.Problem) throws -> Outcome? {
    switch problem.reason {
    case .unknownName(let item, _), .severalMatches(let item, _, _):
      if let entry = latestEntry(problem).leavingOut(item) { return try answer(entry) }
    case .noMigraineToEnd:
      break
    }
    try stopWaiting(for: problem.id)
    return nil
  }

  private func answer(_ entry: SpokenEntry) throws -> Outcome {
    if waitingEntries?.contains(entry.id) == true { _ = try wait(entry) }
    return try add(entry)
  }

  /// Siri may have added the pain since the problem was found.
  private func latestEntry(_ problem: SpokenEntry.Problem) -> SpokenEntry {
    waitingEntries?.entry(problem.id) ?? problem.entry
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

  private func keep(_ changed: MigraineLog) {
    let previous = log
    log = changed
    let namesChanged = [ItemKind.cause, .medication].contains {
      previous?.listedItems($0) != changed.listedItems($0)
    }
    if namesChanged { updateSiriNames() }
  }
}
