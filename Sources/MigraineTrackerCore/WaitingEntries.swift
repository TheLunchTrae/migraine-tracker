import Foundation

/// Entries logged while the log couldn't be read or saved. Each has a file of its own, because a
/// locked phone can create a file but can't open one that is already there.
public struct WaitingEntries: Sendable {
  private struct Contents: Codable {
    var version: Int
    var entry: SpokenEntry
  }

  private static let version = 1

  public let folder: URL

  public init(beside file: MigraineLogFile) {
    folder = file.url.deletingPathExtension().appendingPathExtension("waiting")
  }

  public var isEmpty: Bool { files.isEmpty }

  /// In the order they happened. A file that can't be read is skipped and left in place.
  public func read() -> [SpokenEntry] {
    files.compactMap(entry(at:)).sorted {
      ($0.time, $0.loggedAt, $0.id.uuidString) < ($1.time, $1.loggedAt, $1.id.uuidString)
    }
  }

  public func entry(_ id: SpokenEntry.ID) -> SpokenEntry? {
    entry(at: file(for: id))
  }

  /// Works even while the phone is locked.
  public func contains(_ id: SpokenEntry.ID) -> Bool {
    FileManager.default.fileExists(atPath: file(for: id).path)
  }

  /// Replaces the waiting entry with the same ID.
  public func write(_ entry: SpokenEntry) throws {
    let data = try JSONEncoder().encode(Contents(version: Self.version, entry: entry))
    #if os(iOS)
      try FileManager.default.createDirectory(
        at: folder, withIntermediateDirectories: true,
        attributes: [.protectionKey: FileProtectionType.completeUnlessOpen])
      try data.write(
        to: file(for: entry.id), options: [.atomic, .completeFileProtectionUnlessOpen])
    #else
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      try data.write(to: file(for: entry.id), options: .atomic)
    #endif
  }

  public func remove(_ id: SpokenEntry.ID) throws {
    guard contains(id) else { return }
    try FileManager.default.removeItem(at: file(for: id))
  }

  private var files: [URL] {
    let contents = try? FileManager.default.contentsOfDirectory(
      at: folder, includingPropertiesForKeys: nil)
    return (contents ?? []).filter { $0.pathExtension == "json" }
  }

  private func file(for id: SpokenEntry.ID) -> URL {
    folder.appending(path: "\(id.uuidString).json")
  }

  private func entry(at url: URL) -> SpokenEntry? {
    guard let data = try? Data(contentsOf: url),
      let contents = try? JSONDecoder().decode(Contents.self, from: data),
      contents.version <= Self.version
    else { return nil }
    return contents.entry
  }
}
