import Foundation
import MigraineTrackerCore
import Testing

@testable import MigraineTracker

@MainActor
struct MigraineIntentTests {
  private let file = MigraineLogFile(
    url: FileManager.default.temporaryDirectory
      .appending(path: UUID().uuidString).appending(path: "log.json"))
  private let now = Date(timeIntervalSince1970: 1_796_900_400)
  private let poorSleep = SpokenItem(id: CommonCause.poorSleep.id, name: "Poor Sleep")

  private var anHourAgo: Date { now.addingTimeInterval(-3600) }

  private func store(isLocked: Bool = false) -> MigraineStore {
    MigraineStore(file: file, isProtectedDataAvailable: { !isLocked })
  }

  @Test func siriOffersEveryPainLevelTheAppDoes() {
    #expect(PainLevel.allCases.map(\.rawValue) == Array(Migraine.painLevels))
  }

  @Test func aMigraineIsSavedWithWhatWasSaidAndSiriSaysItBack() throws {
    let store = self.store()
    let reply = try store.logMigraine(
      start: anHourAgo, end: now, painLevel: .seven, causes: [poorSleep], now: now, timeZone: .gmt)
    let migraine = try #require(store.log?.migraines.first)
    #expect(migraine.start == anHourAgo)
    #expect(migraine.end == now)
    #expect(migraine.painLevel == 7)
    #expect(migraine.causeIDs == [CommonCause.poorSleep.id])
    #expect(reply.contains("Pain 7"))
    #expect(reply.contains("Poor Sleep"))
  }

  @Test func aMigraineStartsNowAndIsStillGoingWhenNothingElseWasSaid() throws {
    let store = self.store()
    _ = try store.logMigraine(now: now, timeZone: .gmt)
    let migraine = try #require(store.log?.migraines.first)
    #expect(migraine.start == now)
    #expect(migraine.end == nil)
    #expect(migraine.painLevel == nil)
  }

  @Test func aSecondMigraineIsLoggedAndTheOneStillGoingIsMentioned() throws {
    let store = self.store()
    _ = try store.logMigraine(start: anHourAgo, now: now, timeZone: .gmt)
    let reply = try store.logMigraine(now: now, timeZone: .gmt)
    #expect(store.log?.migraines.count == 2)
    #expect(reply.contains(SiriReplies.moment(anHourAgo, in: .gmt, now: now)))
  }

  @Test func whileLockedSiriSaysNothingFromTheLog() throws {
    let locked = store(isLocked: true)
    func replies() throws -> [String] {
      [
        try locked.logMigraine(painLevel: .seven, now: now, timeZone: .gmt),
        try locked.endMigraine(now: now, timeZone: .gmt),
      ]
    }
    let withoutHistory = try replies()
    _ = try store().logMigraine(start: anHourAgo, now: now, timeZone: .gmt)
    locked.read()
    #expect(locked.log?.migraines.isEmpty == false)
    #expect(try replies() == withoutHistory)
    #expect(withoutHistory[0].contains("Pain 7"))
  }

  @Test func aCauseSiriDoesNotKnowIsSaidBackAndKeptForTheApp() throws {
    let store = self.store()
    let reply = try store.logMigraine(
      causes: [SpokenItem(name: "Red Wine")], now: now, timeZone: .gmt)
    #expect(reply.contains("Red Wine"))
    #expect(store.log?.migraines.isEmpty == true)
    #expect(store.problems.count == 1)
  }

  @Test func impossibleTimesSaveNothing() throws {
    let store = self.store()
    let later = now.addingTimeInterval(60)
    #expect(throws: SiriFailure.inFuture) { try store.logMigraine(start: later, now: now) }
    #expect(throws: SiriFailure.inFuture) {
      try store.logMigraine(start: anHourAgo, end: later, now: now)
    }
    #expect(throws: SiriFailure.endNotAfterStart) {
      try store.logMigraine(start: now, end: anHourAgo, now: now)
    }
    #expect(throws: SiriFailure.endWithoutStart) {
      try store.logMigraine(end: anHourAgo, now: now)
    }
    #expect(throws: SiriFailure.inFuture) { try store.endMigraine(at: later, now: now) }
    store.read()
    #expect(store.log == MigraineLog())
  }

  @Test func siriSaysSoWhenAMigraineCannotBeSaved() throws {
    try Data().write(to: file.url.deletingLastPathComponent())
    #expect(throws: SiriFailure.notSaved) { try store().logMigraine(now: now) }
  }

  @Test func endingAMigraineChangesTheOneStillGoing() throws {
    let store = self.store()
    _ = try store.logMigraine(start: anHourAgo, now: now, timeZone: .gmt)
    let end = now.addingTimeInterval(-600)
    let reply = try store.endMigraine(at: end, now: now, timeZone: .gmt)
    #expect(store.log?.migraines.map(\.end) == [end])
    #expect(reply.contains(SiriReplies.moment(anHourAgo, in: .gmt, now: now)))
    #expect(reply.contains(SiriReplies.moment(end, in: .gmt, now: now)))
  }

  @Test func endingAMigraineWhenNoneIsGoingChangesNothing() throws {
    let store = self.store()
    _ = try store.endMigraine(now: now, timeZone: .gmt)
    #expect(store.log == MigraineLog())
    #expect(store.problems.isEmpty)
  }
}
