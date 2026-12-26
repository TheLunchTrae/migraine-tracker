/// The days to total. The past periods end today and include it.
public enum TotalsPeriod: Hashable, Sendable {
  case pastWeek
  case pastMonth
  case pastYear
  case allTime
  /// Includes both days, in either order.
  case custom(CalendarDay, CalendarDay)

  /// The first day is nil for all time.
  func bounds(today: CalendarDay) -> (first: CalendarDay?, last: CalendarDay) {
    switch self {
    case .pastWeek: (today.adding(-6, .day), today)
    case .pastMonth: (today.adding(-1, .month).adding(1, .day), today)
    case .pastYear: (today.adding(-1, .year).adding(1, .day), today)
    case .allTime: (nil, today)
    case .custom(let one, let other): (min(one, other), min(max(one, other), today))
    }
  }
}
