import Foundation

/// A date on the calendar, independent of any time zone.
public struct CalendarDay: Hashable, Comparable, Codable, Sendable {
  public let year: Int
  public let month: Int
  public let day: Int

  public init(year: Int, month: Int, day: Int) {
    self.year = year
    self.month = month
    self.day = day
  }

  public init(_ date: Date, in timeZone: TimeZone) {
    let components = Self.calendar(in: timeZone).dateComponents(
      [.year, .month, .day], from: date)
    self.init(year: components.year ?? 0, month: components.month ?? 0, day: components.day ?? 0)
  }

  /// The day at the clock time that `time` shows in the time zone.
  public func date(atTimeOf time: Date, in timeZone: TimeZone) -> Date {
    let calendar = Self.calendar(in: timeZone)
    var components = calendar.dateComponents([.hour, .minute], from: time)
    components.year = year
    components.month = month
    components.day = day
    return calendar.date(from: components) ?? time
  }

  func end(in timeZone: TimeZone) -> Date {
    let calendar = Self.calendar(in: timeZone)
    let start = calendar.startOfDay(for: date(atTimeOf: .distantPast, in: timeZone))
    return calendar.date(byAdding: .day, value: 1, to: start) ?? start
  }

  public static func < (left: Self, right: Self) -> Bool {
    (left.year, left.month, left.day) < (right.year, right.month, right.day)
  }

  /// Every day from `first` to `last`, or only `first` when `last` is earlier.
  static func days(from first: Self, through last: Self) -> [Self] {
    let calendar = calendar(in: .gmt)
    var days = [first]
    while let latest = days.last, latest < last,
      let next = calendar.date(
        byAdding: .day, value: 1, to: latest.date(atTimeOf: .distantPast, in: .gmt))
    {
      days.append(Self(next, in: .gmt))
    }
    return days
  }

  private static func calendar(in timeZone: TimeZone) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    return calendar
  }
}
