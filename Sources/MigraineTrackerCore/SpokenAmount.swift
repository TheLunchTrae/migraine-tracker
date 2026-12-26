import Foundation

/// What a spoken number means as an amount of a medication.
public enum SpokenAmount: Equatable, Sendable {
  case amount(DoseAmount)
  /// More than one way to take that much, such as 12 mg as three 4 mg or two 6 mg.
  case choices([DoseAmount])
  /// Not an amount the medication is listed with, so it may have been misheard.
  case unlisted(DoseAmount)
  /// A medication without a list of strengths, and no unit was said.
  case needsUnit

  /// The number has to be above zero. `medicationID` is nil for a name that wasn't matched.
  public init(
    _ number: Double, unit: DoseAmount.Unit?, of medicationID: ItemID?, lastAmount: DoseAmount?
  ) {
    if let lastAmount, Self.isSame(lastAmount.total, number),
      unit == nil || unit == lastAmount.unit
    {
      self = .amount(lastAmount)
      return
    }
    guard let medication = medicationID.flatMap({ CommonMedication(rawValue: $0.rawValue) }) else {
      self = unit.map { .amount(Self.asSaid(number, $0)) } ?? .needsUnit
      return
    }
    let unit = unit ?? medication.unit
    let strengths = unit == medication.unit ? medication.strengths : []
    if let strength = strengths.first(where: { Self.isSame($0, number) }) {
      self = .amount(DoseAmount(strength: strength, unit: unit))
      return
    }
    let multiples = (2...4).flatMap { count in
      strengths.filter { Self.isSame($0 * Double(count), number) }
        .map { DoseAmount(strength: $0, unit: unit, count: count) }
    }
    self =
      switch multiples.count {
      case 0: .unlisted(Self.asSaid(number, unit))
      case 1: .amount(multiples[0])
      default: .choices(multiples)
      }
  }

  private static func asSaid(_ number: Double, _ unit: DoseAmount.Unit) -> DoseAmount {
    if unit == .tablets, let count = Int(exactly: number) {
      return DoseAmount(strength: 1, unit: unit, count: count)
    }
    return DoseAmount(strength: number, unit: unit)
  }

  private static func isSame(_ first: Double, _ second: Double) -> Bool {
    abs(first - second) < 0.0001
  }
}
