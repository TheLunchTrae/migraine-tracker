import MigraineTrackerCore
import Observation

@MainActor
@Observable
final class MigraineStore {
  enum Failure: Error {
    case logIsNotOpen
  }

  /// Nil until the saved log has been read, so nothing can be saved over a log that couldn't be.
  private(set) var log: MigraineLog?
  private(set) var readError: (any Error)?
  private let file: MigraineLogFile?
  private let reloadWidgets: () -> Void

  init(file: MigraineLogFile?, reloadWidgets: @escaping () -> Void = {}) {
    self.file = file
    self.reloadWidgets = reloadWidgets
  }

  /// Reloads the widgets too, which may have failed to read the log or be in another time zone.
  func read() {
    defer { reloadWidgets() }
    do {
      guard let file else { throw Failure.logIsNotOpen }
      log = try file.read()
      readError = nil
    } catch {
      log = nil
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
}
