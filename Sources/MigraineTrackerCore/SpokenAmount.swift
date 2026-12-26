import Foundation

/// How much someone said they took. The medication and the last amount taken say what it means.
public struct SpokenAmount: Codable, Hashable, Sendable {
  public let number: Double
  public let unit: DoseAmount.Unit?

  /// Nil unless the number is above zero.
  public init?(_ number: Double, unit: DoseAmount.Unit? = nil) {
    guard number > 0, number.isFinite else { return nil }
    self.number = number
    self.unit = unit
  }

  /// Taken the same way as last time when that's as much. Otherwise as one or a few of a listed
  /// strength when only one fits, and as it was said when none or several do. Nil when no unit was
  /// said and the medication has no usual one.
  func doseAmount(of medicationID: ItemID, lastAmount: DoseAmount?) -> DoseAmount? {
    if let lastAmount, isNumber(lastAmount.total), unit == nil || unit == lastAmount.unit {
      return lastAmount
    }
    let medication = CommonMedication(rawValue: medicationID.rawValue)
    guard let unit = unit ?? medication?.unit ?? lastAmount?.unit else { return nil }
    let strengths = unit == medication?.unit ? medication?.strengths ?? [] : []
    if let strength = strengths.first(where: isNumber) {
      return DoseAmount(strength: strength, unit: unit)
    }
    let multiples = (2...4).flatMap { count in
      strengths.filter { isNumber($0 * Double(count)) }
        .map { DoseAmount(strength: $0, unit: unit, count: count) }
    }
    if multiples.count == 1 { return multiples[0] }
    if unit == .tablets, let count = Int(exactly: number) {
      return DoseAmount(strength: 1, unit: unit, count: count)
    }
    return DoseAmount(strength: number, unit: unit)
  }

  private func isNumber(_ other: Double) -> Bool {
    abs(other - number) < 0.0001
  }
}

extension SpokenAmount {
  /// Splits an amount from the start or end of what was said, such as "50 mg of sumatriptan" or
  /// "Imitrex 50". Nil without one.
  public static func split(from text: String) -> (amount: SpokenAmount, name: String)? {
    let amountFirst =
      /(?<number>[0-9]+(?:\.[0-9]+)?)(?:\s*(?<unit>mg|milligrams?|units?|tablets?))?\s+(?:of\s+)?(?<name>\S.*)/
      .ignoresCase()
    let amountLast =
      /(?<name>\S.*?)\s+(?<number>[0-9]+(?:\.[0-9]+)?)(?:\s*(?<unit>mg|milligrams?|units?|tablets?))?/
      .ignoresCase()
    let text = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    let number: Substring
    let unitName: Substring?
    let name: Substring
    if let match = text.wholeMatch(of: amountFirst) {
      (number, unitName, name) = (match.number, match.unit, match.name)
    } else if let match = text.wholeMatch(of: amountLast) {
      (number, unitName, name) = (match.number, match.unit, match.name)
    } else {
      return nil
    }
    let unit: DoseAmount.Unit? =
      switch unitName?.lowercased().first {
      case "m": .milligrams
      case "u": .units
      case "t": .tablets
      default: nil
      }
    guard let amount = Double(number).flatMap({ SpokenAmount($0, unit: unit) }) else { return nil }
    return (amount, String(name))
  }
}
