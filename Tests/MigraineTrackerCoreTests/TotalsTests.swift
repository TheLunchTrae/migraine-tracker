import Foundation
import MigraineTrackerCore
import Testing

private let newYork = TimeZone(identifier: "America/New_York") ?? .gmt
private let tokyo = TimeZone(identifier: "Asia/Tokyo") ?? .gmt
private let sumatriptan = CommonMedication.sumatriptan.id
private let ibuprofen = CommonMedication.ibuprofen.id
private let rimegepant = CommonMedication.rimegepant.id

private func day(_ year: Int, _ month: Int, _ day: Int) -> CalendarDay {
  CalendarDay(year: year, month: month, day: day)
}

private func date(_ text: String) throws -> Date {
  try Date(text, strategy: .iso8601)
}

/// Noon in New York.
private func noon(_ day: CalendarDay) -> Date {
  day.start(in: newYork).addingTimeInterval(12 * 3600)
}

private func migraine(
  on day: CalendarDay, causes: Set<ItemID> = [], doses: [Dose] = []
) -> Migraine {
  Migraine(
    start: noon(day), end: noon(day).addingTimeInterval(3600), timeZone: newYork,
    causeIDs: causes, doses: doses)
}

private func log(_ migraines: Migraine...) -> MigraineLog {
  var log = MigraineLog()
  for migraine in migraines { log.save(migraine) }
  return log
}

private func dose(
  of medicationID: ItemID = sumatriptan, on day: CalendarDay = day(2026, 12, 26),
  helped: Bool? = nil, before: Int? = nil, after: Int? = nil, minutes: Int? = nil
) -> Dose {
  Dose(
    medicationID: medicationID, time: noon(day), helped: helped, painBefore: before,
    painAfter: after, minutesToRelief: minutes)
}

extension MigraineLog {
  fileprivate func totals(
    _ period: TotalsPeriod, today: CalendarDay = day(2026, 12, 26)
  ) -> Totals {
    totals(for: period, now: noon(today), timeZone: newYork)
  }
}

@Test func averagesCountDaysWithoutAMigraine() throws {
  let totals = log(migraine(on: day(2025, 12, 27)), migraine(on: day(2026, 6, 1)))
    .totals(.allTime)
  #expect(totals.dayCount == 365)
  #expect(totals.migraineCount == 2)
  let perDay = try #require(totals.averageMigraines(per: .day))
  let perWeek = try #require(totals.averageMigraines(per: .week))
  let perMonth = try #require(totals.averageMigraines(per: .month))
  let perYear = try #require(totals.averageMigraines(per: .year))
  #expect(abs(perDay - 2 / 365) < 0.0001)
  #expect(abs(perWeek - perDay * 7) < 0.0001)
  #expect(abs(perMonth * 12 - perYear) < 0.0001)
  #expect(abs(perYear - perDay * 365.2425) < 0.0001)
}

@Test func daysBeforeTheFirstEntryAreNotCounted() {
  var log = log(migraine(on: day(2026, 12, 20)))
  #expect(log.totals(.pastYear).days == day(2026, 12, 20)...day(2026, 12, 26))
  log.logTreatment(CommonMedication.erenumab.id, on: day(2026, 12, 1))
  #expect(log.totals(.pastYear).days == day(2026, 12, 1)...day(2026, 12, 26))
}

@Test func pastPeriodsEndTodayAndStartAWeekMonthOrYearEarlier() {
  let log = log(migraine(on: day(2020, 1, 1)))
  #expect(log.totals(.pastWeek).days == day(2026, 12, 20)...day(2026, 12, 26))
  #expect(log.totals(.pastMonth).days == day(2026, 11, 27)...day(2026, 12, 26))
  #expect(log.totals(.pastYear).days == day(2025, 12, 27)...day(2026, 12, 26))
  let endOfMarch = day(2027, 3, 31)
  #expect(log.totals(.pastMonth, today: endOfMarch).days == day(2027, 3, 1)...endOfMarch)
  let endOfFebruary = day(2027, 2, 28)
  #expect(log.totals(.pastMonth, today: endOfFebruary).days == day(2027, 1, 29)...endOfFebruary)
}

@Test func aCustomPeriodIncludesBothDaysAndStopsAtToday() {
  let log = log(
    migraine(on: day(2026, 11, 30)), migraine(on: day(2026, 12, 1)),
    migraine(on: day(2026, 12, 10)), migraine(on: day(2026, 12, 11)))
  let past = log.totals(.custom(day(2026, 12, 1), day(2026, 12, 10)))
  #expect(past.migraineCount == 2)
  #expect(past.dayCount == 10)
  #expect(log.totals(.custom(day(2026, 12, 10), day(2026, 12, 1))) == past)
  let future = log.totals(.custom(day(2026, 12, 11), day(2027, 3, 1)))
  #expect(future.days == day(2026, 12, 11)...day(2026, 12, 26))
}

@Test func anAverageNeedsEnoughDaysForItsUnit() {
  func units(firstDay: CalendarDay) -> [Totals.AverageUnit] {
    let totals = log(migraine(on: firstDay)).totals(.allTime)
    return Totals.AverageUnit.allCases.filter { totals.averageMigraines(per: $0) != nil }
  }
  #expect(units(firstDay: day(2026, 12, 21)) == [])
  #expect(units(firstDay: day(2026, 12, 20)) == [.day, .week])
  #expect(units(firstDay: day(2026, 11, 29)) == [.day, .week, .month])
  #expect(units(firstDay: day(2025, 12, 27)) == [.day, .week, .month, .year])
}

@Test(arguments: [day(2026, 12, 26), day(2027, 3, 1), day(2028, 3, 1)])
func aPastMonthOrYearIsLongEnoughForItsOwnAverage(today: CalendarDay) {
  let log = log(migraine(on: day(2020, 1, 1)))
  #expect(log.totals(.pastMonth, today: today).averageMigraines(per: .month) == 0)
  #expect(log.totals(.pastYear, today: today).averageMigraines(per: .year) == 0)
}

@Test func aPeriodBeforeAnythingWasLoggedHasNoAverages() {
  for totals in [
    MigraineLog().totals(.allTime),
    log(migraine(on: day(2026, 12, 20))).totals(.custom(day(2026, 1, 1), day(2026, 1, 31))),
  ] {
    #expect(totals.days == nil)
    #expect(totals.dayCount == 0)
    #expect(totals.averageMigraines(per: .day) == nil)
    #expect(totals.migraineTrend.isEmpty)
    #expect(totals.relief.isEmpty)
  }
}

@Test func aMigrainePastMidnightCountsOnceOnItsStartDay() throws {
  let overnight = Migraine(
    start: try date("2026-12-24T22:00:00-05:00"), end: try date("2026-12-26T02:00:00-05:00"),
    timeZone: newYork)
  let totals = log(migraine(on: day(2026, 12, 20)), overnight).totals(.pastWeek)
  #expect(totals.migraineTrend.map(\.migraineCount) == [1, 0, 0, 0, 1, 0, 0])
  #expect(log(overnight).totals(.custom(day(2026, 12, 25), day(2026, 12, 26))).migraineCount == 0)
}

@Test func aMigraineStillGoingCounts() {
  let totals = log(Migraine(start: noon(day(2026, 12, 25)), timeZone: newYork)).totals(.pastWeek)
  #expect(totals.migraineTrend.map(\.migraineCount) == [1, 0])
}

@Test func aMigraineAndItsDosesCountOnTheDayWhereTheyWereLogged() throws {
  let start = try date("2026-12-27T01:00:00+09:00")
  let log = log(Migraine(start: start, timeZone: tokyo, doses: [dose()]))
  let days = log.totals(for: .allTime, now: start, timeZone: tokyo).migraineTrend
    .filter { $0.migraineCount == 1 }.map(\.days)
  let loggedDay = day(2026, 12, 27)
  #expect(days == [loggedDay...loggedDay])
  let loggedDayTotals = log.totals(
    for: .custom(loggedDay, loggedDay), now: start, timeZone: tokyo)
  #expect(loggedDayTotals.medications.map(\.timesTaken) == [1])
}

@Test func anEntryFromATimeZoneAheadCountsBeforeThatDayStartsHere() throws {
  let start = try date("2026-12-27T01:00:00+09:00")
  let log = log(Migraine(start: start, timeZone: tokyo), migraine(on: day(2026, 1, 1)))
  let totals = log.totals(for: .pastWeek, now: start, timeZone: newYork)
  #expect(totals.migraineCount == 1)
  #expect(totals.dayCount == 7)
}

@Test func daysAreCountedAcrossClockChanges() {
  let fall = log(migraine(on: day(2026, 10, 31))).totals(.allTime, today: day(2026, 11, 2))
  #expect(fall.dayCount == 3)
  let spring = log(migraine(on: day(2026, 3, 7))).totals(.allTime, today: day(2026, 3, 9))
  #expect(spring.dayCount == 3)
  #expect(spring.migraineTrend.map(\.migraineCount) == [1, 0, 0])
}

@Test func causesAreRankedByMigrainesThenName() throws {
  var log = MigraineLog()
  let wine = try add("wine", in: &log)
  let perfume = try add("Perfume", in: &log)
  let stress = CommonCause.stress.id
  log.save(migraine(on: day(2026, 12, 20), causes: [wine, stress, perfume]))
  log.save(migraine(on: day(2026, 12, 21), causes: [stress]))
  log.removeItem(wine, from: .cause)
  let renamed = log.renameItem(perfume, to: "Zinnias", in: .cause)
  #expect(renamed)
  let causes = log.totals(.allTime).causes
  #expect(causes.map(\.item.name) == ["Stress", "wine", "Zinnias"])
  #expect(causes.map(\.migraineCount) == [2, 1, 1])
  let laterCauses = log.totals(.custom(day(2026, 12, 21), day(2026, 12, 26))).causes
  #expect(laterCauses.map(\.id) == [stress])
}

@Test func medicationsAreRankedByTimesTakenIncludingTreatments() {
  var log = log(
    migraine(
      on: day(2026, 12, 20),
      doses: [
        dose(of: sumatriptan, on: day(2026, 12, 20)), dose(of: ibuprofen, on: day(2026, 12, 20)),
        dose(of: ibuprofen, on: day(2026, 12, 21)),
      ]))
  log.logTreatment(sumatriptan, on: day(2026, 12, 22))
  log.logTreatment(sumatriptan, on: day(2026, 12, 23))
  log.logTreatment(CommonMedication.erenumab.id, on: day(2026, 12, 23))
  let all = log.totals(.allTime).medications
  #expect(all.map(\.id) == [sumatriptan, ibuprofen, CommonMedication.erenumab.id])
  #expect(all.map(\.timesTaken) == [3, 2, 1])
}

@Test func aDoseCountsOnTheDayItWasTaken() {
  let log = log(migraine(on: day(2026, 12, 20), doses: [dose(on: day(2026, 12, 21), helped: true)]))
  let totals = log.totals(.custom(day(2026, 12, 21), day(2026, 12, 21)))
  #expect(totals.migraineCount == 0)
  #expect(totals.medications.map(\.timesTaken) == [1])
  #expect(totals.relief.helped?.doseCount == 1)
}

@Test func medicationTypesFollowHowRimegepantWasTaken() throws {
  var log = MigraineLog()
  let ginger = try add("Ginger", to: .medication, in: &log)
  log.save(
    migraine(on: day(2026, 12, 20), doses: [dose(of: rimegepant), dose(of: ginger), dose()]))
  log.logTreatment(rimegepant, on: day(2026, 12, 20))
  log.logTreatment(rimegepant, on: day(2026, 12, 22))
  log.removeItem(ginger, from: .medication)
  let totals = log.totals(.allTime)
  #expect(
    totals.medicationTypes.map(\.type) == [
      .common(.preventive), .common(.triptan), .common(.otherAcute), .custom,
    ])
  #expect(totals.medicationTypes.map(\.timesTaken) == [2, 1, 1, 1])
  #expect(totals.medications.first?.timesTaken == 3)
}

@Test func anAcuteMedicationLoggedAsATreatmentKeepsItsType() {
  var log = MigraineLog()
  log.logTreatment(sumatriptan, on: day(2026, 12, 20))
  #expect(log.totals(.allTime).medicationTypes.map(\.type) == [.common(.triptan)])
}

@Test func reliefUsesOnlyTheDosesThatWereAnswered() throws {
  let relief = log(
    migraine(
      on: day(2026, 12, 26),
      doses: [
        dose(helped: true, before: 8, after: 0, minutes: 30),
        dose(helped: true, before: 5, after: 6, minutes: 45),
        dose(helped: false, before: 9),
        dose(of: ibuprofen, helped: true, after: 1, minutes: 1440),
        dose(of: ibuprofen),
      ])
  ).totals(.allTime).relief
  let helped = try #require(relief.helped)
  #expect(helped.share == 0.75)
  #expect(helped.doseCount == 4)
  let pain = try #require(relief.pain)
  #expect([pain.before, pain.after, pain.change] == [6.5, 3, -3.5])
  #expect(pain.doseCount == 2)
  #expect(relief.timeToRelief?.typicalMinutes == 45)
  #expect(relief.timeToRelief?.doseCount == 3)
}

@Test func theTypicalTimeIsBetweenTheMiddleTwoWhenTheCountIsEven() {
  let doses = [1440, 60, 15, 30].map { dose(helped: true, minutes: $0) }
  let relief = log(migraine(on: day(2026, 12, 26), doses: doses)).totals(.allTime).relief
  #expect(relief.timeToRelief?.typicalMinutes == 45)
}

@Test func reliefIsMissingRatherThanZeroWhenNobodyAnswered() {
  let unanswered = log(migraine(on: day(2026, 12, 26), doses: [dose()])).totals(.allTime)
  #expect(unanswered.relief.isEmpty)
  let didNotHelp = log(migraine(on: day(2026, 12, 26), doses: [dose(helped: false)]))
  #expect(didNotHelp.totals(.allTime).relief.helped?.share == 0)
}

@Test func reliefIsKeptApartForEachMedication() throws {
  let medications = log(
    migraine(
      on: day(2026, 12, 25),
      doses: [
        dose(on: day(2026, 12, 25), helped: true), dose(on: day(2026, 12, 26), helped: false),
        dose(of: ibuprofen, helped: false),
      ])
  ).totals(.allTime).medications
  #expect(medications.map { $0.relief.helped?.share } == [0.5, 0])
  #expect(
    medications.map { $0.reliefTrend.map { $0.relief.helped?.share } } == [[1, 0], [nil, 0]])
}

@Test func emptyPartsOfATrendAreZeroMigrainesAndMissingRelief() {
  let totals = log(
    migraine(
      on: day(2026, 12, 23),
      doses: [dose(on: day(2026, 12, 23), helped: true, before: 8, after: 2, minutes: 60)]),
    migraine(
      on: day(2026, 12, 25), doses: [dose(on: day(2026, 12, 25), helped: true, before: 4, after: 4)]
    )
  ).totals(.pastWeek)
  #expect(totals.migraineTrend.map(\.migraineCount) == [1, 0, 1, 0])
  #expect(totals.reliefTrend.map { $0.relief.helped?.share } == [1, nil, 1, nil])
  #expect(totals.reliefTrend.map { $0.relief.pain?.change } == [-6, nil, 0, nil])
  #expect(
    totals.reliefTrend.map { $0.relief.timeToRelief?.typicalMinutes } == [60, nil, nil, nil])
}

@Test func weeksInATrendEndToday() {
  let totals = log(migraine(on: day(2026, 1, 1)), migraine(on: day(2026, 12, 19)))
    .totals(.pastMonth)
  #expect(totals.trendInterval == .week)
  #expect(totals.migraineTrend.last?.days == day(2026, 12, 20)...day(2026, 12, 26))
  #expect(totals.migraineTrend.first?.days == day(2026, 11, 27)...day(2026, 11, 28))
  #expect(totals.migraineTrend.map(\.migraineCount) == [0, 0, 0, 1, 0])
}

@Test func monthsInATrendFollowTheCalendarAcrossTheYear() {
  let totals = log(
    migraine(on: day(2025, 1, 1)), migraine(on: day(2025, 12, 31)), migraine(on: day(2026, 1, 1))
  ).totals(.pastYear)
  #expect(totals.trendInterval == .month)
  #expect(totals.migraineTrend.first?.days == day(2025, 12, 27)...day(2025, 12, 31))
  #expect(totals.migraineTrend.last?.days == day(2026, 12, 1)...day(2026, 12, 26))
  #expect(totals.migraineTrend.map(\.migraineCount) == [1, 1] + Array(repeating: 0, count: 11))
}

@Test func manyYearsAreShownByYear() {
  let totals = log(migraine(on: day(2021, 5, 1)), migraine(on: day(2024, 2, 29))).totals(.allTime)
  #expect(totals.trendInterval == .year)
  #expect(totals.migraineTrend.map(\.migraineCount) == [1, 0, 0, 1, 0, 0])
}

@Test func theMainAverageIsOverLessThanTheWholePeriod() {
  func unit(firstDay: CalendarDay, _ period: TotalsPeriod) -> Totals.AverageUnit? {
    log(migraine(on: firstDay)).totals(period).mainAverageUnit
  }
  let longAgo = day(2020, 1, 1)
  #expect(unit(firstDay: longAgo, .pastWeek) == .day)
  #expect(unit(firstDay: longAgo, .pastMonth) == .week)
  #expect(unit(firstDay: longAgo, .pastYear) == .month)
  #expect(unit(firstDay: longAgo, .allTime) == .year)
  #expect(unit(firstDay: day(2026, 12, 21), .pastYear) == nil)
}

@Test func aSmallAverageDoesNotLookLikeNone() {
  #expect(averageText(1.0 / 365) != averageText(0))
}
