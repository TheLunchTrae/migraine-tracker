import Foundation

public struct Migraine: Identifiable, Codable, Equatable, Sendable {
  public let id: UUID
  public var start: Date
  /// Nil while the migraine is still going.
  public var end: Date?
  /// The spoken entry that ended it, so that adding the entry again doesn't end another one.
  var endedByEntryID: UUID?
  /// Where the migraine was logged. Its days and times stay the same after traveling.
  public let timeZoneIdentifier: String
  /// From `painLevels`. Nil when it wasn't rated, which isn't the same as no pain.
  public var painLevel: Int?
  public var causeIDs: Set<ItemID>
  public var doses: [Dose]

  public static let painLevels = 1...10

  public init(
    id: UUID = UUID(), start: Date, end: Date? = nil, timeZone: TimeZone,
    painLevel: Int? = nil, causeIDs: Set<ItemID> = [], doses: [Dose] = []
  ) {
    self.id = id
    self.start = start
    self.end = end
    self.timeZoneIdentifier = timeZone.identifier
    self.painLevel = painLevel
    self.causeIDs = causeIDs
    self.doses = doses
  }

  /// A starting point for logging a migraine on a day: still going if the day is today, and an
  /// hour within the day otherwise.
  public init(on day: CalendarDay, now: Date, timeZone: TimeZone) {
    let isToday = day == CalendarDay(now, in: timeZone)
    guard !isToday else {
      self.init(start: now, timeZone: timeZone)
      return
    }
    let end = min(
      day.date(atTimeOf: now, in: timeZone).addingTimeInterval(3600), day.end(in: timeZone))
    self.init(start: end.addingTimeInterval(-3600), end: end, timeZone: timeZone)
  }

  public var timeZone: TimeZone { TimeZone(identifier: timeZoneIdentifier) ?? .gmt }

  /// A dose taken now if the migraine is still going, and when it started otherwise.
  public func newDose(of medicationID: ItemID, now: Date) -> Dose {
    Dose(medicationID: medicationID, time: end == nil ? now : start)
  }

  public var hasValidTimes: Bool {
    guard let end = wholeMinutes.end else { return true }
    return wholeMinutes.start < end
  }

  /// The days the migraine touched. One that ends exactly at midnight doesn't touch the next day.
  public func days(now: Date) -> [CalendarDay] {
    let lastMoment = end.map { $0.addingTimeInterval(-1) } ?? now
    return CalendarDay.days(
      from: CalendarDay(start, in: timeZone), through: CalendarDay(lastMoment, in: timeZone))
  }

  var wholeMinutes: Self {
    var migraine = self
    migraine.start = start.wholeMinute
    migraine.end = end?.wholeMinute
    migraine.doses = doses.map { dose in
      var dose = dose
      dose.time = dose.time.wholeMinute
      return dose
    }
    return migraine
  }
}

extension Date {
  var wholeMinute: Date {
    Date(timeIntervalSince1970: (timeIntervalSince1970 / 60).rounded(.down) * 60)
  }
}
