import AppIntents
import MigraineTrackerCore

struct MedicationEntity: AppEntity {
  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Medication"
  static let defaultQuery = MedicationQuery()

  let id: String
  /// What to put in a `SpokenEntry`. It has no ID when the name wasn't matched.
  let item: SpokenItem
  /// Part of the medication because a phrase for Siri can include only one value.
  let amount: SpokenAmount?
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
  /// Shortcuts save it, so its form can't change.
  let id: String
  let item: SpokenItem
  let amount: SpokenAmount?
  let synonyms: [String]

  var title: String { amount.map { "\(item.name) \($0.text)" } ?? item.name }

  fileprivate init(_ item: Item, amount: SpokenAmount? = nil) {
    self.init(
      SpokenItem(id: item.id, name: item.name), brandNames: item.brandNames, amount: amount)
  }

  /// The ID that was asked for has the name from before an item was renamed.
  fileprivate init(
    _ item: SpokenItem, brandNames: [String] = [], amount: SpokenAmount? = nil, id: String? = nil
  ) {
    self.item = item
    self.amount = amount
    guard let amount else {
      self.id = id ?? item.identifier
      synonyms = brandNames
      return
    }
    self.id =
      id
      ?? "\(amount.number) \(amount.unit?.rawValue ?? "")\(Self.amountSeparator)\(item.identifier)"
    // All of these may count toward Apple's limit of 1,000 phrases for the app.
    synonyms =
      ([item.name] + brandNames).map { "\($0) \(amount.spelledOutText)" }
      + ["\(amount.spelledOutText) of \(item.name)"]
  }

  private static let amountSeparator: Character = "@"

  /// Splits an ID into the amount, if it has one, and the identifier of the item.
  fileprivate static func parts(of id: String) -> (amount: SpokenAmount?, item: String) {
    guard let separator = id.firstIndex(of: amountSeparator) else { return (nil, id) }
    let amount = id[..<separator].split(
      separator: " ", maxSplits: 1, omittingEmptySubsequences: false)
    guard amount.count == 2, let number = Double(amount[0]) else { return (nil, id) }
    let unit = DoseAmount.Unit(rawValue: String(amount[1]))
    return (SpokenAmount(number, unit: unit), String(id[id.index(after: separator)...]))
  }
}

extension MigraineStore {
  /// Includes items that can't be looked up now or were removed, so that logging can ask about them.
  func siriItems(for identifiers: [String], in kind: ItemKind) -> [SiriItem] {
    let offered = itemSource().offeredItems(kind)
    return identifiers.compactMap { identifier in
      let (amount, itemIdentifier) = SiriItem.parts(of: identifier)
      guard let spoken = SpokenItem(identifier: itemIdentifier) else { return nil }
      let item = offered.first { $0.id == spoken.id }
      return SiriItem(
        SpokenItem(id: spoken.id, name: item?.name ?? spoken.name),
        brandNames: item?.brandNames ?? [], amount: amount, id: identifier)
    }
  }

  /// The items the name means. Without any, the name as it was said, after the ones starting with
  /// it for searching in Shortcuts. Siri may ask which one is meant when there are several.
  func siriItems(matching name: String, in kind: ItemKind) -> [SiriItem] {
    guard !name.allSatisfy(\.isWhitespace) else { return suggestedSiriItems(kind) }
    let source = itemSource()
    let matches = source.items(named: name, in: kind)
    guard matches.isEmpty else { return matches.map { SiriItem($0) } }
    if kind == .medication, let (amount, name) = SpokenAmount.split(from: name) {
      let matches = source.items(named: name, in: kind)
      guard matches.isEmpty else { return matches.map { SiriItem($0, amount: amount) } }
      // Without a unit, the number may be part of a name the app doesn't know.
      if amount.unit != nil { return [SiriItem(SpokenItem(name: name), amount: amount)] }
    }
    return source.items(startingWith: name, in: kind).map { SiriItem($0) }
      + [SiriItem(SpokenItem(name: name))]
  }

  /// Only the built-in items, because Apple says it may collect what App Shortcuts suggest. The
  /// person's own names are found when Siri asks for one, or by searching in Shortcuts.
  func suggestedSiriItems(_ kind: ItemKind) -> [SiriItem] {
    kind.builtInItems.map { SiriItem($0) } + (kind == .medication ? Self.listedDoses : [])
  }

  private static var listedDoses: [SiriItem] {
    CommonMedication.allCases.flatMap { medication in
      // Tablets have one listed strength, and people often take two.
      let numbers = medication.unit == .tablets ? [1, 2] : medication.strengths
      return numbers.map {
        SiriItem(medication.item, amount: SpokenAmount($0, unit: medication.unit))
      }
    }
  }

  /// An empty log has only the built-in items.
  private func itemSource() -> MigraineLog {
    readableLog() ?? MigraineLog()
  }
}
