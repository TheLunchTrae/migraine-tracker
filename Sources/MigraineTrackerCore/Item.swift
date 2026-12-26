import Foundation

/// Something a migraine can refer to by ID, so it can be renamed without losing its history.
public struct Item: Identifiable, Hashable, Sendable {
  public let id: ItemID
  public let name: String
}

public struct ItemID: RawRepresentable, Hashable, Codable, Sendable {
  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }
}

public enum ItemKind: Sendable {
  case cause
  case medication

  /// There are no built-in medications, so that the app doesn't seem to recommend any.
  public var builtInItems: [Item] {
    switch self {
    case .cause: CommonCause.allCases.map(\.item)
    case .medication: []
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
