import Foundation
import MigraineTrackerCore
import Testing

private let start = Date(timeIntervalSince1970: 1_796_900_400)
private let hour = 3600.0
private let sumatriptan = CommonMedication.sumatriptan.id

private func spoken(_ medication: CommonMedication) -> SpokenItem {
  SpokenItem(id: medication.id, name: medication.name)
}

private func milligrams(_ strength: Double) -> DoseAmount {
  DoseAmount(strength: strength, unit: .milligrams)
}

private func entry(
  _ kind: SpokenEntry.Kind, loggedAt: Date = start, timeZone: TimeZone = .gmt
) -> SpokenEntry {
  SpokenEntry(loggedAt: loggedAt, timeZone: timeZone, kind: kind)
}

private func took(
  _ medication: SpokenItem, _ amount: SpokenAmount? = nil, at time: Date
) -> SpokenEntry {
  entry(.medication(medication, amount: amount, time: time))
}

private func problem(adding entry: SpokenEntry, to log: MigraineLog) -> SpokenEntry.Problem.Reason?
{
  var changed = log
  do {
    try changed.add(entry)
    return nil
  } catch {
    #expect(changed == log)
    #expect(error.entry == entry)
    return error.reason
  }
}

@Test func aSpokenMigraineStartsWhenItWasLoggedAndIsStillGoing() throws {
  var log = MigraineLog()
  let spoken = entry(.migraine(causes: [SpokenItem(name: "stress")]))
  let added = try log.add(spoken)
  let migraine = try #require(log.migraines.first)
  #expect(added == .migraine(migraine))
  #expect(migraine.id == spoken.id)
  #expect(migraine.start == start)
  #expect(migraine.end == nil)
  #expect(migraine.painLevel == nil)
  #expect(migraine.causeIDs == [CommonCause.stress.id])
}

@Test func addingASpokenMigraineAgainChangesNothing() throws {
  var log = MigraineLog()
  let spoken = entry(.migraine(causes: []))
  try log.add(spoken)
  var edited = log.migraines[0]
  edited.painLevel = 7
  log.save(edited)
  let saved = log
  #expect(try log.add(spoken) == .migraine(edited))
  #expect(log == saved)
}

@Test func endingAMigraineEndsTheLastOneToStart() throws {
  var log = MigraineLog()
  let earlier = Migraine(start: start, timeZone: .gmt)
  let later = Migraine(start: start.addingTimeInterval(hour), timeZone: .gmt)
  let notYetStarted = Migraine(start: start.addingTimeInterval(hour * 3), timeZone: .gmt)
  for migraine in [later, earlier, notYetStarted] { log.save(migraine) }
  let end = start.addingTimeInterval(hour * 2 + 20)
  let ending = entry(.endMigraine(at: end))
  try log.add(ending)
  let added = try log.add(ending)
  let ended = try #require(log.migraines.first { $0.id == later.id })
  #expect(ended.end == start.addingTimeInterval(hour * 2))
  #expect(added == .endedMigraine(ended))
  #expect(log.migraines.count { $0.end == nil } == 2)
}

@Test func twoMigrainesCanEndInTheSameMinute() throws {
  var log = MigraineLog()
  log.save(Migraine(start: start, timeZone: .gmt))
  log.save(Migraine(start: start.addingTimeInterval(hour), timeZone: .gmt))
  let end = start.addingTimeInterval(hour * 2)
  try log.add(entry(.endMigraine(at: end)))
  try log.add(entry(.endMigraine(at: end.addingTimeInterval(20))))
  #expect(log.migraines.map(\.end) == [end, end])
}

@Test func endingAMigraineNeedsOneThatIsGoing() {
  var log = MigraineLog()
  log.save(Migraine(start: start, end: start.addingTimeInterval(hour), timeZone: .gmt))
  log.save(Migraine(start: start.addingTimeInterval(hour * 3), timeZone: .gmt))
  let ending = entry(.endMigraine(at: start.addingTimeInterval(hour * 2)))
  #expect(problem(adding: ending, to: log) == .noMigraineToEnd)
}

@Test(arguments: [-1.0, 0, 60, 120, 121])
func aMedicationJoinsAMigraineOnlyWhileItLasted(minutes: Double) throws {
  var log = MigraineLog()
  log.save(Migraine(start: start, end: start.addingTimeInterval(hour * 2), timeZone: .gmt))
  let time = start.addingTimeInterval(minutes * 60)
  let spoken = took(spoken(.sumatriptan), SpokenAmount(50), at: time)
  let added = try log.add(spoken)
  let again = try log.add(spoken)
  #expect(added == again)
  let migraine = log.migraines[0]
  if (0...120).contains(minutes) {
    let dose = try #require(migraine.doses.first)
    #expect(added == .dose(dose, in: migraine))
    #expect(migraine.doses.map(\.id) == [spoken.id])
    #expect(dose.time == time)
    #expect(dose.amount == milligrams(50))
    #expect(log.treatments.isEmpty)
  } else {
    #expect(migraine.doses.isEmpty)
    #expect(added == .treatment(log.treatments[0]))
    #expect(log.treatments.map(\.id) == [spoken.id])
  }
}

@Test(arguments: [
  (CommonMedication.onabotulinumtoxinA, false), (.rimegepant, true), (.ibuprofen, true),
])
func onlyAPreventiveStaysOutOfAMigraine(medication: CommonMedication, joins: Bool) throws {
  var log = MigraineLog()
  log.save(Migraine(start: start, timeZone: .gmt))
  try log.add(took(spoken(medication), at: start.addingTimeInterval(hour)))
  #expect(log.migraines[0].doses.count == (joins ? 1 : 0))
  #expect(log.treatments.count == (joins ? 0 : 1))
}

@Test func theSameMedicationCanBeLoggedTwiceOnADay() throws {
  let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))
  let day = CalendarDay(year: 2026, month: 12, day: 10)
  let morning = day.start(in: tokyo).addingTimeInterval(hour)
  var log = MigraineLog()
  for (hours, strength) in [(0.0, 50.0), (6, 100)] {
    try log.add(
      SpokenEntry(
        loggedAt: morning, timeZone: tokyo,
        kind: .medication(
          spoken(.sumatriptan), amount: SpokenAmount(strength),
          time: morning.addingTimeInterval(hour * hours))))
  }
  #expect(log.treatments(on: day).map(\.amount) == [milligrams(50), milligrams(100)])
  #expect(log.lastAmount(of: sumatriptan) == milligrams(100))
  let totals = log.totals(for: .allTime, now: morning, timeZone: tokyo)
  #expect(totals.medications.map(\.timesTaken) == [2])
  log.deleteTreatment(log.treatments[0].id)
  #expect(log.treatments(on: day).map(\.amount) == [milligrams(100)])
}

@Test func withoutAnAmountTheLastOneBeforeItsOwnTimeIsUsed() throws {
  var log = MigraineLog()
  let medication = spoken(.sumatriptan)
  try log.add(took(medication, at: start))
  #expect(log.treatments[0].amount == nil)
  log.save(
    Migraine(
      start: start.addingTimeInterval(hour), timeZone: .gmt,
      doses: [2.0, 5].map {
        Dose(
          medicationID: sumatriptan, time: start.addingTimeInterval(hour * $0),
          amount: milligrams($0 * 10))
      }))
  let nextWeek = start.addingTimeInterval(86400 * 7)
  try log.add(took(medication, SpokenAmount(100), at: nextWeek))

  func amount(after hours: Double, said: SpokenAmount? = nil) throws -> DoseAmount? {
    var log = log
    guard
      case .dose(let dose, _) = try log.add(
        took(medication, said, at: start.addingTimeInterval(hour * hours)))
    else { return nil }
    return dose.amount
  }
  #expect(try amount(after: 1) == nil)
  #expect(try amount(after: 3) == milligrams(20))
  #expect(try amount(after: 6) == milligrams(50))
  #expect(try amount(after: 6, said: SpokenAmount(25)) == milligrams(25))
  #expect(try amount(after: 1, said: SpokenAmount(7, unit: .milligrams)) == milligrams(7))
  #expect(log.lastAmount(of: sumatriptan) == milligrams(100))
}

@Test(arguments: [
  ("sumatriptan", [CommonMedication.sumatriptan]), (" IMITRÉX ", [.sumatriptan]),
  ("Botox", [.onabotulinumtoxinA]), ("Nurtec", [.rimegepant]),
  ("acetaminophen", [.acetaminophen]), ("Zomig", [.zolmitriptan]),
  ("caffeine", []), ("suma", []), ("Advil PM", []), (" ", []),
])
func aSpokenNameMatchesWholeNamesOnly(name: String, medications: [CommonMedication]) {
  let found = MigraineLog().items(named: name, in: .medication)
  #expect(Set(found.map(\.id)) == Set(medications.map(\.id)))
}

@Test func aNameThatIsUnknownOrMatchesSeveralNeedsThePerson() throws {
  var log = MigraineLog()
  let wine = SpokenItem(name: "Red Wine")
  let withWine = entry(.migraine(causes: [SpokenItem(name: "Stress"), wine]))
  #expect(problem(adding: withWine, to: log) == .unknownName(wine, .cause))

  let own = try add("Imitrex", to: .medication, in: &log)
  let imitrex = SpokenItem(name: "imitrex")
  let ambiguous = took(imitrex, at: start)
  guard
    case .severalMatches(imitrex, .medication, let matches) = problem(
      adding: ambiguous, to: log)
  else {
    Issue.record("Two medications have this name")
    return
  }
  #expect(Set(matches.map(\.id)) == [own, sumatriptan])
  try log.add(ambiguous.replacing(imitrex, with: own))
  #expect(log.treatments.map(\.medicationID) == [own])
}

@Test func aRemovedItemIsUnknownUntilItIsAddedAgain() throws {
  var log = MigraineLog()
  let ginger = try add("Ginger", to: .medication, in: &log)
  log.logTreatment(ginger, on: CalendarDay(start, in: .gmt))
  log.removeItem(ginger, from: .medication)
  let spoken = SpokenItem(id: ginger, name: "Ginger")
  let taken = took(spoken, at: start)
  #expect(problem(adding: taken, to: log) == .unknownName(spoken, .medication))
  _ = try add("Ginger", to: .medication, in: &log)
  #expect(problem(adding: taken, to: log) == nil)
}

@Test func leavingOutACauseKeepsTheMigraineButAMedicationHasNothingElse() throws {
  let wine = SpokenItem(name: "Red Wine")
  let migraine = entry(.migraine(painLevel: 4, causes: [SpokenItem(name: "Stress"), wine]))
  var log = MigraineLog()
  try log.add(try #require(migraine.leavingOut(wine)))
  #expect(log.migraines.map(\.causeIDs) == [[CommonCause.stress.id]])
  #expect(log.migraines.map(\.painLevel) == [4])
  #expect(took(wine, at: start).leavingOut(wine) == nil)
}

@Test func entriesAfterAMigraineThatNeedsThePersonWaitForIt() throws {
  let wine = SpokenItem(name: "Red Wine")
  let before = took(spoken(.ibuprofen), at: start.addingTimeInterval(-hour))
  let unknown = took(SpokenItem(name: "Ginger"), at: start.addingTimeInterval(-60))
  let migraine = entry(.migraine(causes: [wine]))
  let dose = took(spoken(.sumatriptan), at: start.addingTimeInterval(hour))
  let end = entry(.endMigraine(at: start.addingTimeInterval(hour * 2)))
  var log = MigraineLog()
  let first = log.add(waiting: [before, unknown, migraine, dose, end])
  #expect(first.addedIDs == [before.id])
  #expect(first.problems.map(\.id) == [unknown.id, migraine.id])

  let answered = try #require(migraine.leavingOut(wine))
  let second = log.add(waiting: [answered, dose, end])
  #expect(second.addedIDs == [migraine.id, dose.id, end.id])
  #expect(second.problems.isEmpty)
  #expect(log.migraines.map { $0.doses.map(\.id) } == [[dose.id]])
  #expect(log.migraines[0].end == start.addingTimeInterval(hour * 2))
}

@Test func whatSiriLoggedWhileAMigraineWasBeingEditedIsKept() throws {
  var log = MigraineLog()
  let removed = Dose(medicationID: CommonMedication.ibuprofen.id, time: start)
  log.save(Migraine(start: start, timeZone: .gmt, doses: [removed]))
  let original = log.migraines[0]
  var edited = original
  edited.painLevel = 6
  edited.doses = [Dose(medicationID: CommonMedication.naproxen.id, time: start)]
  let taken = took(spoken(.sumatriptan), at: start.addingTimeInterval(hour))
  try log.add(taken)
  try log.add(entry(.endMigraine(at: start.addingTimeInterval(hour * 2))))
  log.save(edited, editedFrom: original)
  let saved = log.migraines[0]
  #expect(saved.painLevel == 6)
  #expect(saved.end == start.addingTimeInterval(hour * 2))
  #expect(saved.doses.map(\.id) == [edited.doses[0].id, taken.id])
}

@Test func movingTheStartPastTheEndSiriLoggedKeepsTheMigraineGoing() throws {
  var log = MigraineLog()
  log.save(Migraine(start: start, timeZone: .gmt))
  let original = log.migraines[0]
  var edited = original
  edited.start = start.addingTimeInterval(hour * 2)
  try log.add(entry(.endMigraine(at: start.addingTimeInterval(hour))))
  log.save(edited, editedFrom: original)
  #expect(log.migraines[0].start == edited.start)
  #expect(log.migraines[0].end == nil)
}

@Test func aMedicationThatIsNotListedCanStillBeNamed() throws {
  var log = MigraineLog()
  log.listsOnlyChosenMedications = true
  log.chosenMedicationIDs = [sumatriptan]
  #expect(log.items(named: "Aleve", in: .medication).map(\.id) == [CommonMedication.naproxen.id])
}

@Test(arguments: [
  SpokenItem(id: ItemID(rawValue: "custom-1"), name: "Salt / Lemon"), SpokenItem(name: "Ginger"),
])
func aSpokenItemIsTheSameFromItsIdentifier(item: SpokenItem) {
  #expect(SpokenItem(identifier: item.identifier) == item)
}
