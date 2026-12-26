import Foundation
import MigraineTrackerCore
import Testing

private let start = Date(timeIntervalSince1970: 1_796_900_400)

private func migraine(causes: Set<CauseID> = []) -> Migraine {
  Migraine(
    start: start, end: start.addingTimeInterval(7200), timeZone: .gmt, causeIDs: causes)
}

@Test func savingAMigraineAgainReplacesIt() {
  var log = MigraineLog()
  var saved = migraine()
  log.save(saved)
  saved.causeIDs = [CommonCause.stress.id]
  log.save(saved)
  #expect(log.migraines == [saved])
  log.deleteMigraine(saved.id)
  #expect(log.migraines.isEmpty)
}

@Test func aDayListsTheMigrainesThatTouchedItInOrder() throws {
  var log = MigraineLog()
  let first = migraine()
  var second = migraine()
  second.start = start.addingTimeInterval(3600)
  log.save(second)
  log.save(first)
  let day = CalendarDay(start, in: .gmt)
  #expect(log.migraines(on: day, now: start).map(\.id) == [first.id, second.id])
  #expect(log.days(now: start) == [day])
  let anotherDay = CalendarDay(start.addingTimeInterval(-86400), in: .gmt)
  #expect(log.migraines(on: anotherDay, now: start).isEmpty)
}

@Test(arguments: ["Red Wine", " red  wine ", "RED WINE", "Réd Wine"])
func addingACauseThatExistsReusesIt(name: String) throws {
  var log = MigraineLog()
  let cause = try add("Red Wine", to: &log)
  let again = log.addCause(named: name)
  #expect(again == cause)
  #expect(log.customCauses(including: []).map(\.name) == ["Red Wine"])
}

@Test func addingACommonCauseReusesTheCommonOne() {
  var log = MigraineLog()
  let stress = log.addCause(named: "stress")
  let blank = log.addCause(named: "  ")
  #expect(stress == CommonCause.stress.id)
  #expect(blank == nil)
  #expect(log.customCauses(including: []).isEmpty)
}

@Test func renamingACauseRenamesItInPastMigraines() throws {
  var log = MigraineLog()
  let cause = try add("Wine", to: &log)
  let other = try add("Perfume", to: &log)
  log.save(migraine(causes: [cause]))
  let renamed = log.renameCause(cause, to: "Red Wine")
  #expect(renamed)
  #expect(log.causes(log.migraines[0].causeIDs).map(\.name) == ["Red Wine"])
  let recapitalized = log.renameCause(cause, to: "red wine")
  #expect(recapitalized)
  for taken in ["perfume", "Stress", " "] {
    let accepted = log.renameCause(cause, to: taken)
    #expect(!accepted)
  }
  #expect(log.causes([cause, other]).map(\.name) == ["Perfume", "red wine"])
}

@Test func removingACauseKeepsItInPastMigraines() throws {
  var log = MigraineLog()
  let used = try add("Red Wine", to: &log)
  let unused = try add("Perfume", to: &log)
  log.save(migraine(causes: [used]))
  log.removeCause(used)
  log.removeCause(unused)
  #expect(log.customCauses(including: []).isEmpty)
  #expect(log.customCauses(including: [used]).map(\.id) == [used])
  #expect(log.causes(log.migraines[0].causeIDs).map(\.name) == ["Red Wine"])
  let restored = log.addCause(named: "red wine")
  #expect(restored == used)
  #expect(log.customCauses(including: []).map(\.id) == [used])
}

@Test func aMigraineIsNotSavedWithACauseThatNoLongerExists() throws {
  var log = MigraineLog()
  let removed = try add("Red Wine", to: &log)
  log.removeCause(removed)
  log.save(migraine(causes: [removed, CommonCause.stress.id]))
  #expect(log.migraines[0].causeIDs == [CommonCause.stress.id])
}

@Test func aRemovedCauseFreesItsNameOnceNoMigraineHasIt() throws {
  var log = MigraineLog()
  let removed = try add("Wine", to: &log)
  let other = try add("Red Wine", to: &log)
  let saved = migraine(causes: [removed])
  log.save(saved)
  log.removeCause(removed)
  let renamedWhileUsed = log.renameCause(other, to: "Wine")
  #expect(!renamedWhileUsed)
  log.deleteMigraine(saved.id)
  let renamedAfterward = log.renameCause(other, to: "Wine")
  #expect(renamedAfterward)
}
