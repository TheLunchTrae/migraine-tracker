import Foundation

public struct MigraineLog: Codable, Equatable, Sendable {
  public private(set) var migraines: [Migraine] = []
  private var customCauses: [CustomCause] = []

  public init() {}

  public func days(now: Date) -> Set<CalendarDay> {
    Set(migraines.flatMap { $0.days(now: now) })
  }

  public func migraines(on day: CalendarDay, now: Date) -> [Migraine] {
    migraines.filter { $0.days(now: now).contains(day) }.sorted { $0.start < $1.start }
  }

  /// Adds the migraine, or replaces the one with its ID.
  public mutating func save(_ migraine: Migraine) {
    var saved = migraine.wholeMinutes
    saved.causeIDs = saved.causeIDs.filter { cause($0) != nil }
    if let index = migraines.firstIndex(where: { $0.id == saved.id }) {
      migraines[index] = saved
    } else {
      migraines.append(saved)
    }
    forgetUnusedRemovedCauses()
  }

  public mutating func deleteMigraine(_ id: Migraine.ID) {
    migraines.removeAll { $0.id == id }
    forgetUnusedRemovedCauses()
  }

  public var commonCauses: [Cause] { CommonCause.allCases.map(\.cause) }

  /// The causes someone added themselves, with removed ones only if they are in `selected`.
  public func customCauses(including selected: Set<CauseID>) -> [Cause] {
    sorted(customCauses.filter { !$0.isHidden || selected.contains($0.id) }.map(\.cause))
  }

  public func causes(_ ids: Set<CauseID>) -> [Cause] {
    sorted(ids.compactMap(cause))
  }

  /// Returns the existing cause when one already has the name, so that its history isn't split.
  /// Returns nil for a blank name.
  public mutating func addCause(named name: String) -> CauseID? {
    let name = Self.trimmed(name)
    guard !name.isEmpty else { return nil }
    if let existing = causeID(named: name) {
      if let index = customCauses.firstIndex(where: { $0.id == existing }) {
        customCauses[index].isHidden = false
      }
      return existing
    }
    let id = CauseID(rawValue: "custom-" + UUID().uuidString)
    customCauses.append(CustomCause(id: id, name: name))
    return id
  }

  /// Returns false, changing nothing, when the name is blank or another cause has it.
  public mutating func renameCause(_ id: CauseID, to name: String) -> Bool {
    let name = Self.trimmed(name)
    guard !name.isEmpty, let index = customCauses.firstIndex(where: { $0.id == id }),
      [nil, id].contains(causeID(named: name))
    else { return false }
    customCauses[index].name = name
    return true
  }

  /// Stops offering a cause. Migraines that already have it keep it.
  public mutating func removeCause(_ id: CauseID) {
    guard let index = customCauses.firstIndex(where: { $0.id == id }) else { return }
    customCauses[index].isHidden = true
    forgetUnusedRemovedCauses()
  }

  private mutating func forgetUnusedRemovedCauses() {
    let used = Set(migraines.flatMap(\.causeIDs))
    customCauses.removeAll { $0.isHidden && !used.contains($0.id) }
  }

  private func cause(_ id: CauseID) -> Cause? {
    CommonCause(rawValue: id.rawValue)?.cause ?? customCauses.first { $0.id == id }?.cause
  }

  private func causeID(named name: String) -> CauseID? {
    let everyCause = commonCauses + customCauses.map(\.cause)
    return everyCause.first { Self.comparable($0.name) == Self.comparable(name) }?.id
  }

  private func sorted(_ causes: [Cause]) -> [Cause] {
    causes.sorted { Self.comparable($0.name) < Self.comparable($1.name) }
  }

  private static func trimmed(_ name: String) -> String {
    name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
  }

  private static func comparable(_ name: String) -> String {
    name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
  }
}
