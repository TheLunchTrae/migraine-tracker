import Foundation
import MigraineTrackerCore
import Testing

private let honolulu = TimeZone(identifier: "Pacific/Honolulu") ?? .gmt
private let newYork = TimeZone(identifier: "America/New_York") ?? .gmt

private func date(_ text: String) throws -> Date {
  try Date(text, strategy: .iso8601)
}

private func december(_ days: Int...) -> [CalendarDay] {
  days.map { CalendarDay(year: 2026, month: 12, day: $0) }
}

@Test func aMigrainePastMidnightTouchesBothDays() throws {
  let migraine = Migraine(
    start: try date("2026-12-10T23:00:00-05:00"), end: try date("2026-12-11T01:00:00-05:00"),
    timeZone: newYork)
  #expect(migraine.days(now: .now) == december(10, 11))
}

@Test func aMigraineEndingAtMidnightDoesNotTouchTheNextDay() throws {
  let migraine = Migraine(
    start: try date("2026-12-10T20:00:00-05:00"), end: try date("2026-12-11T00:00:00-05:00"),
    timeZone: newYork)
  #expect(migraine.days(now: .now) == december(10))
}

@Test func aMigraineStillGoingTouchesEveryDayUntilNow() throws {
  let migraine = Migraine(start: try date("2026-12-10T20:00:00-05:00"), timeZone: newYork)
  #expect(migraine.days(now: try date("2026-12-12T08:00:00-05:00")) == december(10, 11, 12))
}

@Test func daysComeFromTheTimeZoneTheMigraineWasLoggedIn() throws {
  let start = try date("2026-12-10T22:00:00-10:00")
  let end = try date("2026-12-10T23:00:00-10:00")
  #expect(Migraine(start: start, end: end, timeZone: honolulu).days(now: end) == december(10))
  #expect(Migraine(start: start, end: end, timeZone: newYork).days(now: end) == december(11))
}

@Test func daysContinueAcrossMonthsAndClockChanges() throws {
  let migraine = Migraine(
    start: try date("2026-10-31T20:00:00-04:00"), end: try date("2026-11-02T08:00:00-05:00"),
    timeZone: newYork)
  #expect(
    migraine.days(now: .now) == [
      CalendarDay(year: 2026, month: 10, day: 31), CalendarDay(year: 2026, month: 11, day: 1),
      CalendarDay(year: 2026, month: 11, day: 2),
    ])
}

@Test func aNewMigraineTodayStartsNowAndIsStillGoing() throws {
  let now = try date("2026-12-10T21:30:00-05:00")
  let migraine = Migraine(
    on: CalendarDay(year: 2026, month: 12, day: 10), now: now, timeZone: newYork)
  #expect(migraine.start == now)
  #expect(migraine.end == nil)
}

@Test func aNewMigraineOnAPastDayIsOverAndHasValidTimes() throws {
  let day = CalendarDay(year: 2026, month: 12, day: 8)
  let migraine = Migraine(
    on: day, now: try date("2026-12-10T21:30:00-05:00"), timeZone: newYork)
  #expect(migraine.start == (try date("2026-12-08T21:30:00-05:00")))
  #expect(migraine.end != nil)
  #expect(migraine.hasValidTimes)
}

@Test func aNewMigraineOnAPastDayStaysWithinItLateAtNight() throws {
  let day = CalendarDay(year: 2026, month: 12, day: 8)
  let now = try date("2026-12-10T23:30:00-05:00")
  let migraine = Migraine(on: day, now: now, timeZone: newYork)
  #expect(migraine.days(now: now) == [day])
  #expect(migraine.hasValidTimes)
}

@Test func theEndHasToBeInALaterMinuteThanTheStart() throws {
  let start = try date("2026-12-10T20:00:10-05:00")
  func hasValidTimes(secondsLater: Double) -> Bool {
    Migraine(start: start, end: start.addingTimeInterval(secondsLater), timeZone: newYork)
      .hasValidTimes
  }
  #expect(!hasValidTimes(secondsLater: -60))
  #expect(!hasValidTimes(secondsLater: 30))
  #expect(hasValidTimes(secondsLater: 60))
}
