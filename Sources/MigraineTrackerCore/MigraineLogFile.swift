import Foundation

/// The log saved as one file. Reading fails, rather than returning an empty log, when a file exists
/// but can't be read, so that a save can't replace data that is still there.
public struct MigraineLogFile: Sendable {
  public enum Failure: Error, Equatable {
    case savedByNewerVersion
  }

  private struct Contents: Codable {
    var version: Int
    var log: MigraineLog
  }

  private struct Version: Codable {
    var version: Int
  }

  private static let version = 1

  public let url: URL

  public init(url: URL) {
    self.url = url
  }

  /// The app and its widgets share this file. Nil when the build lacks the App Group entitlement.
  public static var shared: Self? {
    #if os(iOS)
      FileManager.default
        .containerURL(
          forSecurityApplicationGroupIdentifier: "group.dev.traejks.migraine-tracker"
        )
        .map { Self(url: $0.appending(path: "Library/Application Support/MigraineLog.json")) }
    #else
      nil
    #endif
  }

  public func read() throws -> MigraineLog {
    let data: Data
    do {
      data = try Data(contentsOf: url)
    } catch CocoaError.fileReadNoSuchFile {
      return MigraineLog()
    }
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    guard try decoder.decode(Version.self, from: data).version <= Self.version else {
      throw Failure.savedByNewerVersion
    }
    return try decoder.decode(Contents.self, from: data).log
  }

  public func write(_ log: MigraineLog) throws {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    let data = try encoder.encode(Contents(version: Self.version, log: log))
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    #if os(iOS)
      try data.write(to: url, options: [.atomic, .completeFileProtection])
    #else
      try data.write(to: url, options: .atomic)
    #endif
  }
}
