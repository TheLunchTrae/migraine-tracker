import Foundation

/// How much was taken, such as two 50 mg tablets.
public struct DoseAmount: Codable, Hashable, Sendable {
  /// The raw values are saved in people's logs, so they can't change.
  public enum Unit: String, Codable, CaseIterable, Sendable {
    case milligrams = "mg"
    case units
    case tablets
  }

  public var strength: Double
  public var unit: Unit
  public var count: Int

  public init(strength: Double, unit: Unit, count: Int = 1) {
    self.strength = strength
    self.unit = unit
    self.count = count
  }

  public var total: Double { strength * Double(count) }
}
