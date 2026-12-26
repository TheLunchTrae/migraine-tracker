import Foundation

/// Such as "1 migraine" or "3 migraines".
public func countText(_ count: Int, _ noun: String) -> String {
  count == 1 ? "1 \(noun)" : "\(count.formatted()) \(noun)s"
}

/// Keeps enough digits that a small average never looks like none.
public func averageText(_ average: Double) -> String {
  if average >= 10 { return average.formatted(.number.precision(.fractionLength(0))) }
  return average.formatted(.number.precision(.significantDigits(1...2)))
}

extension Totals.AverageUnit {
  public var title: String {
    switch self {
    case .day: "Average per Day"
    case .week: "Average per Week"
    case .month: "Average per Month"
    case .year: "Average per Year"
    }
  }
}

extension Relief.Helped {
  /// Such as "3 of 4 doses (75%)".
  public var summary: String {
    let percent = share.formatted(.percent.precision(.fractionLength(0)))
    return "\(helpedCount) of \(countText(doseCount, "dose")) (\(percent))"
  }
}
