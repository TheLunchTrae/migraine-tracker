import AppIntents
import MigraineTrackerCore

struct MedicationEntity: AppEntity {
  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Medication"
  static let defaultQuery = MedicationQuery()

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
  let synonyms: [String]

  fileprivate init(_ item: Item) {
    self.item = SpokenItem(id: item.id, name: item.name)
    id = self.item.identifier
    synonyms = item.brandNames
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
      guard let spoken = SpokenItem(identifier: identifier) else { return nil }
      let item = offered.first { $0.id == spoken.id }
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
    let spoken = SpokenItem(name: name)
    return source.items(startingWith: name, in: kind).map(SiriItem.init)
      + [SiriItem(id: spoken.identifier, item: spoken, synonyms: [])]
  }

  /// Only the built-in items, because Apple says it may collect what App Shortcuts suggest. The
  /// person's own names are found when Siri asks for one, or by searching in Shortcuts.
  func suggestedSiriItems(_ kind: ItemKind) -> [SiriItem] {
    kind.builtInItems.map(SiriItem.init)
  }

  /// An empty log has only the built-in items.
  private func itemSource() -> MigraineLog {
    readableLog() ?? MigraineLog()
  }
}
