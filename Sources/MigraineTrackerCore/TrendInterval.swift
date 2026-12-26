/// How much time each point of a trend covers.
public enum TrendInterval: Sendable {
  case day
  case week
  case month
  case year

  init(dayCount: Int) {
    switch dayCount {
    case ...14: self = .day
    case ...182: self = .week
    case ...1096: self = .month
    default: self = .year
    }
  }

  /// Weeks are counted back from the last day, so the latest one is always whole. Months and years
  /// follow the calendar. The ranges at either end hold only the days that are in `days`.
  func ranges(in days: ClosedRange<CalendarDay>) -> [ClosedRange<CalendarDay>] {
    var ranges: [ClosedRange<CalendarDay>] = []
    var last = days.upperBound
    while last >= days.lowerBound {
      let first = max(firstDay(ofRangeEnding: last), days.lowerBound)
      ranges.append(first...last)
      last = first.adding(-1, .day)
    }
    return ranges.reversed()
  }

  private func firstDay(ofRangeEnding last: CalendarDay) -> CalendarDay {
    switch self {
    case .day: last
    case .week: last.adding(-6, .day)
    case .month: CalendarDay(year: last.year, month: last.month, day: 1)
    case .year: CalendarDay(year: last.year, month: 1, day: 1)
    }
  }
}
