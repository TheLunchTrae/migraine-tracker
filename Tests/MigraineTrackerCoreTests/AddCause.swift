import MigraineTrackerCore
import Testing

func add(_ name: String, to log: inout MigraineLog) throws -> CauseID {
  let id = log.addCause(named: name)
  return try #require(id)
}
