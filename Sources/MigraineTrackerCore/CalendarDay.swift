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

  public func start(in timeZone: TimeZone) -> Date {
    Self.calendar(in: timeZone).startOfDay(for: date(atTimeOf: .distantPast, in: timeZone))
  }

  /// The first moment of the next day.
  public func end(in timeZone: TimeZone) -> Date {
    adding(1, .day).start(in: timeZone)
  }

  public static func < (left: Self, right: Self) -> Bool {
    (left.year, left.month, left.day) < (right.year, right.month, right.day)
  }

  /// Every day from `first` to `last`, or only `first` when `last` is earlier.
  static func days(from first: Self, through last: Self) -> [Self] {
    (0...max(0, first.daysUntil(last))).map { first.adding($0, .day) }
  }

  /// Keeps to the last day of a shorter month, so a month before March 31 is the end of February.
  func adding(_ value: Int, _ component: Calendar.Component) -> Self {
    let date = Self.calendar(in: .gmt).date(
      byAdding: component, value: value, to: start(in: .gmt))
    return date.map { Self($0, in: .gmt) } ?? self
  }

  func daysUntil(_ later: Self) -> Int {
    Self.calendar(in: .gmt).dateComponents(
      [.day], from: start(in: .gmt), to: later.start(in: .gmt)
    ).day ?? 0
  }

  private static func calendar(in timeZone: TimeZone) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    return calendar
  }
}
