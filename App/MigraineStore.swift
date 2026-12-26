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

  init(file: MigraineLogFile?) {
    self.file = file
  }

  func read() {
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
    return result
  }
}
