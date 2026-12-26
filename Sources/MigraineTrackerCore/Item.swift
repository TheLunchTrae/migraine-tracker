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

extension Sequence<Item> {
  /// The items with the search text anywhere in their names, or all of them when it's blank.
  public func matching(_ search: String) -> [Item] {
    let search = MigraineLog.comparable(MigraineLog.trimmed(search))
    return filter { search.isEmpty || MigraineLog.comparable($0.name).contains(search) }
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
