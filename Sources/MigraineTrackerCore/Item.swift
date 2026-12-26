import Foundation

/// Something a migraine can refer to by ID, so it can be renamed without losing its history.
public struct Item: Identifiable, Hashable, Sendable {
  public let id: ItemID
  public let name: String
  public let brandNames: [String]

  init(id: ItemID, name: String, brandNames: [String] = []) {
    self.id = id
    self.name = name
    self.brandNames = brandNames
  }

  /// The brand that makes a search find this item, or nil when its own name already does.
  public func brandName(matching search: String) -> String? {
    guard !Self.matches(name, search) else { return nil }
    return brandNames.first { Self.matches($0, search) }
  }

  fileprivate static func matches(_ name: String, _ search: String) -> Bool {
    let search = MigraineLog.comparable(MigraineLog.trimmed(search))
    return search.isEmpty || MigraineLog.comparable(name).contains(search)
  }
}

public struct ItemID: RawRepresentable, Hashable, Codable, Sendable {
  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }
}

extension Sequence<Item> {
  /// The items with the search text anywhere in their names or brand names, or all of them when
  /// it's blank.
  public func matching(_ search: String) -> [Item] {
    filter { Item.matches($0.name, search) || $0.brandName(matching: search) != nil }
  }
}

public enum ItemKind: Sendable {
  case cause
  case medication

  public var builtInItems: [Item] {
    switch self {
    case .cause: CommonCause.allCases.map(\.item)
    case .medication: CommonMedication.allCases.map(\.item)
    }
  }
}

/// An item someone added. Removing one that past migraines use only hides it.
struct CustomItem: Codable, Equatable, Sendable {
  let id: ItemID
  var name: String
  var isHidden = false

  var item: Item { Item(id: id, name: name) }
}
