import Foundation
import MigraineTrackerCore
import Testing

private let time = Date(timeIntervalSinceReferenceDate: 818_600_400.25)

private func withWaitingEntries(_ body: (WaitingEntries) throws -> Void) throws {
  let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: folder) }
  try body(WaitingEntries(beside: MigraineLogFile(url: folder.appending(path: "Log.json"))))
}

private func entry(_ kind: SpokenEntry.Kind, loggedAfter seconds: Double = 0) -> SpokenEntry {
  SpokenEntry(loggedAt: time.addingTimeInterval(seconds), timeZone: .gmt, kind: kind)
}

@Test func waitingEntriesReadBackInTheOrderTheyHappened() throws {
  try withWaitingEntries { waiting in
    #expect(waiting.isEmpty)
    #expect(waiting.read().isEmpty)
    let ginger = SpokenItem(name: "Ginger")
    let last = entry(.endMigraine(at: time.addingTimeInterval(60)))
    let third = entry(.medication(ginger, time: time), loggedAfter: 20)
    let second = entry(
      .medication(ginger, amount: DoseAmount(strength: 2.5, unit: .milligrams), time: time),
      loggedAfter: 10)
    let first = entry(
      .migraine(start: time.addingTimeInterval(-3600), end: time, painLevel: 3, causes: [ginger]),
      loggedAfter: 30)
    for entry in [last, third, second, first] { try waiting.write(entry) }
    #expect(waiting.read() == [first, second, third, last])
    try waiting.remove(second.id)
    try waiting.remove(second.id)
    #expect(waiting.read() == [first, third, last])
  }
}

@Test func writingAnEntryAgainReplacesIt() throws {
  try withWaitingEntries { waiting in
    let first = entry(.migraine(causes: []))
    let rated = SpokenEntry(
      id: first.id, loggedAt: first.loggedAt, timeZone: .gmt,
      kind: .migraine(painLevel: 7, causes: []))
    try waiting.write(first)
    try waiting.write(rated)
    #expect(waiting.read() == [rated])
    #expect(waiting.entry(first.id) == rated)
  }
}

/// An entry written by version 1 of the file, which every later version has to read.
@Test func theFirstVersionOfAWaitingEntryStillReads() throws {
  try withWaitingEntries { waiting in
    let id = try #require(UUID(uuidString: "5E0F4A52-6E0B-4B0E-9C63-0C7F4B0E1A11"))
    let expected = SpokenEntry(
      id: id, loggedAt: time, timeZone: .gmt,
      kind: .medication(
        SpokenItem(id: CommonMedication.sumatriptan.id, name: "Sumatriptan"),
        amount: DoseAmount(strength: 50, unit: .milligrams, count: 2), time: time))
    try waiting.write(expected)
    let saved = """
      {"version":1,"entry":{"id":"\(id)","loggedAt":818600400.25,"timeZoneIdentifier":"GMT",\
      "kind":{"medication":{"_0":{"id":"sumatriptan","name":"Sumatriptan"},\
      "amount":{"strength":50,"unit":"mg","count":2},"time":818600400.25}}}}
      """
    try Data(saved.utf8).write(to: waiting.folder.appending(path: "\(id).json"))
    #expect(waiting.read() == [expected])
  }
}

@Test(arguments: [nil, #""version":2"#])
func aWaitingEntryThatCannotBeReadIsLeftInPlace(newerVersion: String?) throws {
  try withWaitingEntries { waiting in
    let readable = entry(.migraine(causes: []))
    try waiting.write(readable)
    let saved = try String(
      contentsOf: waiting.folder.appending(path: "\(readable.id).json"), encoding: .utf8)
    let contents = newerVersion.map { saved.replacing(#""version":1"#, with: $0) } ?? "damaged"
    #expect(contents != saved)
    let id = UUID()
    try Data(contents.utf8).write(to: waiting.folder.appending(path: "\(id).json"))
    #expect(waiting.read() == [readable])
    #expect(waiting.contains(id))
  }
}
