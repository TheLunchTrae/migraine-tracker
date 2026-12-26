import Foundation
import MigraineTrackerCore
import Testing

private let newYork = TimeZone(identifier: "America/New_York") ?? .gmt

private func date(_ text: String) throws -> Date {
  try Date(text, strategy: .iso8601)
}

private func timeline(
  of log: MigraineLog, period: TotalsPeriod = .pastWeek, now: Date
) throws -> TotalsTimeline {
  try withFile { file in
    try file.write(log)
    return TotalsTimeline(file: file, period: period, now: now, timeZone: newYork)
  }
}

private func withFile<Result>(_ body: (MigraineLogFile) throws -> Result) throws -> Result {
  let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: folder) }
  return try body(MigraineLogFile(url: folder.appending(path: "Log/MigraineLog.json")))
}

@Test func eachMidnightShowsWhatTheTotalsWillBeThen() throws {
  let now = try date("2026-12-26T21:00:00-05:00")
  var log = MigraineLog()
  log.save(Migraine(start: try date("2026-12-21T12:00:00-05:00"), end: now, timeZone: newYork))
  let timeline = try timeline(of: log, now: now)

  #expect(timeline.entries.first?.date == now)
  #expect(timeline.entries.dropFirst().first?.date == (try date("2026-12-27T00:00:00-05:00")))
  #expect(timeline.refreshDate == (try date("2026-12-27T00:00:00-05:00")))
  let shown = timeline.entries.dropLast()
  for entry in shown {
    let expected = log.totals(for: .pastWeek, now: entry.date, timeZone: newYork)
    #expect(entry.content == .totals(expected))
  }
  let counts = shown.map { entry -> Int? in
    guard case .totals(let totals) = entry.content else { return nil }
    return totals.migraineCount
  }
  #expect(counts == [1, 1, 0, 0, 0, 0, 0, 0])
}

@Test func totalsAreNotShownPastTheDaysWorkedOut() throws {
  let now = try date("2026-12-26T21:00:00-05:00")
  let timeline = try timeline(of: .sample(now: now, timeZone: newYork), now: now)
  #expect(timeline.entries.last?.content == .outOfDate)
  #expect(timeline.entries.last?.date == (try date("2027-01-03T00:00:00-05:00")))
}

@Test func midnightsFollowDaylightSavingTime() throws {
  let now = try date("2027-03-13T12:00:00-05:00")
  let timeline = try timeline(of: .sample(now: now, timeZone: newYork), now: now)
  #expect(
    timeline.entries.dropFirst().prefix(2).map(\.date) == [
      try date("2027-03-14T00:00:00-05:00"), try date("2027-03-15T00:00:00-04:00"),
    ])
}

@Test func anEmptyLogIsNotATotalOfZero() throws {
  let now = try date("2026-12-26T21:00:00-05:00")
  let timeline = try timeline(of: MigraineLog(), now: now)
  #expect(timeline.entries.dropLast().allSatisfy { $0.content == .nothingLogged })
}

@Test func aLogThatCannotBeReadIsTriedAgainAndNeverLooksEmpty() throws {
  let now = try date("2026-12-26T21:00:00-05:00")
  let noFile = TotalsTimeline(file: nil, period: .allTime, now: now, timeZone: newYork)
  #expect(noFile.entries.map(\.content) == [.logUnreadable])
  try withFile { file in
    try file.write(MigraineLog())
    for (contents, expected) in [
      ("damaged", TotalsTimeline.Content.logUnreadable),
      (#"{"version":2,"entries":[]}"#, .logSavedByNewerVersion),
    ] {
      try Data(contents.utf8).write(to: file.url)
      let timeline = TotalsTimeline(file: file, period: .allTime, now: now, timeZone: newYork)
      #expect(timeline.entries.map(\.content) == [expected])
      #expect(timeline.refreshDate > now)
    }
  }
}

@Test(arguments: [TotalsPeriod.pastWeek, .pastMonth, .pastYear, .allTime])
func theSampleHasSomethingForEveryWidget(period: TotalsPeriod) throws {
  let now = try date("2026-12-26T00:10:00-05:00")
  let totals = MigraineLog.sample(now: now, timeZone: newYork)
    .totals(for: period, now: now, timeZone: newYork)
  #expect(totals.migraineCount > 0)
  #expect(totals.mainAverageUnit != nil)
  #expect(!totals.causes.isEmpty)
  #expect(totals.medications.first?.relief.helped != nil)
}
