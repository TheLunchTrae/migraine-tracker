import AppIntents
import MigraineTrackerCore

struct MedicationEntity: AppEntity {
  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Medication"
  static let defaultQuery = MedicationQuery()

  let id: String
  /// What to put in a `SpokenEntry`. It has no ID when the name wasn't matched.
  let item: SpokenItem
  /// Part of the medication because a phrase for Siri can include only one value.
  let amount: DoseAmount?
  private let title: String
  private let synonyms: [String]

  init(_ siriItem: SiriItem) {
    id = siriItem.id
    item = siriItem.item
    amount = siriItem.amount
    title = siriItem.title
    synonyms = siriItem.synonyms
  }

  var displayRepresentation: DisplayRepresentation {
    DisplayRepresentation(name: title, synonyms: synonyms)
  }
}

struct MedicationQuery: EntityStringQuery {
  @Dependency var store: MigraineStore

  @MainActor
  func entities(for identifiers: [String]) async throws -> [MedicationEntity] {
    store.siriItems(for: identifiers, in: .medication).map(MedicationEntity.init)
  }

  @MainActor
  func entities(matching string: String) async throws -> [MedicationEntity] {
    store.siriItems(matching: string, in: .medication).map(MedicationEntity.init)
  }

  @MainActor
  func suggestedEntities() async throws -> [MedicationEntity] {
    store.suggestedSiriItems(.medication).map(MedicationEntity.init)
  }
}

struct CauseEntity: AppEntity {
  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Cause"
  static let defaultQuery = CauseQuery()

  let id: String
  /// What to put in a `SpokenEntry`. It has no ID when the name wasn't matched.
  let item: SpokenItem
  private let synonyms: [String]

  init(_ siriItem: SiriItem) {
    id = siriItem.id
    item = siriItem.item
    synonyms = siriItem.synonyms
  }

  var displayRepresentation: DisplayRepresentation {
    DisplayRepresentation(name: item.name, synonyms: synonyms)
  }
}

struct CauseQuery: EntityStringQuery {
  @Dependency var store: MigraineStore

  @MainActor
  func entities(for identifiers: [String]) async throws -> [CauseEntity] {
    store.siriItems(for: identifiers, in: .cause).map(CauseEntity.init)
  }

  @MainActor
  func entities(matching string: String) async throws -> [CauseEntity] {
    store.siriItems(matching: string, in: .cause).map(CauseEntity.init)
  }

  @MainActor
  func suggestedEntities() async throws -> [CauseEntity] {
    store.suggestedSiriItems(.cause).map(CauseEntity.init)
  }
}

extension DisplayRepresentation {
  fileprivate init(name: String, synonyms: [String]) {
    self.init(title: "\(name)", synonyms: synonyms.map { "\($0)" as LocalizedStringResource })
  }
}

/// A cause or medication as Siri and Shortcuts know it.
struct SiriItem: Equatable, Sendable {
  let id: String
  let item: SpokenItem
  var amount: DoseAmount?
  let synonyms: [String]

  var title: String { amount.map { "\(item.name) \($0.text)" } ?? item.name }

  fileprivate init(_ item: Item) {
    self.item = SpokenItem(id: item.id, name: item.name)
    id = self.item.identifier
    synonyms = item.brandNames
  }

  /// The medication with one of its listed strengths. Shortcuts save the ID, so its form can't
  /// change.
  fileprivate init(_ medication: CommonMedication, strength: Double) {
    let plain = SiriItem(medication.item)
    let amount = DoseAmount(strength: strength, unit: medication.unit)
    item = plain.item
    self.amount = amount
    id = "\(strength)\(Self.strengthSeparator)\(plain.id)"
    // All of these may count toward Apple's limit of 1,000 phrases for the app.
    synonyms =
      ([item.name] + plain.synonyms).map { "\($0) \(amount.spelledOutText)" }
      + ["\(amount.spelledOutText) of \(item.name)"]
  }

  private static let strengthSeparator: Character = "@"

  /// Splits an ID into the strength, if it has one, and the ID of the medication or cause.
  fileprivate static func parts(of id: String) -> (strength: Double?, id: String) {
    let parts = id.split(separator: strengthSeparator, maxSplits: 1)
    guard parts.count == 2, let strength = Double(parts[0]) else { return (nil, id) }
    return (strength, String(parts[1]))
  }

  /// Whether this is what was said, however the unit is written.
  fileprivate func isNamed(_ name: String) -> Bool {
    func comparable(_ text: String) -> String {
      text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        .replacing(/milligrams?/, with: "mg").filter { !$0.isWhitespace }
    }
    let name = comparable(name)
    return synonyms.contains { comparable($0) == name }
  }

  /// Keeps the ID that was asked for, which has the name from before an item was renamed.
  fileprivate init(id: String, item: SpokenItem, synonyms: [String]) {
    self.id = id
    self.item = item
    self.synonyms = synonyms
  }
}

extension MigraineStore {
  /// Includes items that can't be looked up now or were removed, so that logging can ask about them.
  func siriItems(for identifiers: [String], in kind: ItemKind) -> [SiriItem] {
    let offered = itemSource().offeredItems(kind)
    return identifiers.compactMap { identifier in
      let (strength, itemIdentifier) = SiriItem.parts(of: identifier)
      guard let spoken = SpokenItem(identifier: itemIdentifier) else { return nil }
      let item = offered.first { $0.id == spoken.id }
      let medication = spoken.id.flatMap { CommonMedication(rawValue: $0.rawValue) }
      if kind == .medication, let strength, let medication {
        return SiriItem(medication, strength: strength)
      }
      return SiriItem(
        id: identifier, item: SpokenItem(id: spoken.id, name: item?.name ?? spoken.name),
        synonyms: item?.brandNames ?? [])
    }
  }

  /// The items the name means. Without any, the name as it was said, after the ones starting with
  /// it for searching in Shortcuts. Siri may ask which one is meant when there are several.
  func siriItems(matching name: String, in kind: ItemKind) -> [SiriItem] {
    guard !name.allSatisfy(\.isWhitespace) else { return suggestedSiriItems(kind) }
    let source = itemSource()
    let matches = source.items(named: name, in: kind)
    guard matches.isEmpty else { return matches.map(SiriItem.init) }
    if kind == .medication, let dose = Self.listedDoses.first(where: { $0.isNamed(name) }) {
      return [dose]
    }
    let spoken = SpokenItem(name: name)
    return source.items(startingWith: name, in: kind).map(SiriItem.init)
      + [SiriItem(id: spoken.identifier, item: spoken, synonyms: [])]
  }

  /// Only the built-in items, because Apple says it may collect what App Shortcuts suggest. The
  /// person's own names are found when Siri asks for one, or by searching in Shortcuts.
  func suggestedSiriItems(_ kind: ItemKind) -> [SiriItem] {
    kind.builtInItems.map(SiriItem.init) + (kind == .medication ? Self.listedDoses : [])
  }

  private static var listedDoses: [SiriItem] {
    CommonMedication.allCases.flatMap { medication in
      medication.strengths.map { SiriItem(medication, strength: $0) }
    }
  }

  /// An empty log has only the built-in items.
  private func itemSource() -> MigraineLog {
    readableLog() ?? MigraineLog()
  }
}
