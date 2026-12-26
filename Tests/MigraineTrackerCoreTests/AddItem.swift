import MigraineTrackerCore
import Testing

func add(_ name: String, to kind: ItemKind = .cause, in log: inout MigraineLog) throws -> ItemID {
  let id = log.addItem(named: name, to: kind)
  return try #require(id)
}
