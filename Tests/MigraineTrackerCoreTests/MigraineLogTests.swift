import Foundation
import MigraineTrackerCore
import Testing

private let start = Date(timeIntervalSince1970: 1_796_900_400)

private func migraine(causes: Set<ItemID> = []) -> Migraine {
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
  let cause = try add("Red Wine", in: &log)
  let again = log.addItem(named: name, to: .cause)
  #expect(again == cause)
  #expect(log.customItems(.cause, including: []).map(\.name) == ["Red Wine"])
}

@Test func addingACommonCauseReusesTheCommonOne() {
  var log = MigraineLog()
  let stress = log.addItem(named: "stress", to: .cause)
  let blank = log.addItem(named: "  ", to: .cause)
  #expect(stress == CommonCause.stress.id)
  #expect(blank == nil)
  #expect(log.customItems(.cause, including: []).isEmpty)
}

@Test func addingACommonMedicationReusesTheCommonOne() {
  var log = MigraineLog()
  let sumatriptan = log.addItem(named: "sumatriptan", to: .medication)
  #expect(sumatriptan == CommonMedication.sumatriptan.id)
  #expect(log.customItems(.medication, including: []).isEmpty)
  var saved = migraine()
  saved.doses = [Dose(medicationID: CommonMedication.sumatriptan.id, time: start)]
  log.save(saved)
  #expect(log.migraines[0].doses == saved.doses)
}

@Test func renamingACauseRenamesItInPastMigraines() throws {
  var log = MigraineLog()
  let cause = try add("Wine", in: &log)
  let other = try add("Perfume", in: &log)
  log.save(migraine(causes: [cause]))
  let renamed = log.renameItem(cause, to: "Red Wine", in: .cause)
  #expect(renamed)
  #expect(log.items(log.migraines[0].causeIDs, in: .cause).map(\.name) == ["Red Wine"])
  let recapitalized = log.renameItem(cause, to: "red wine", in: .cause)
  #expect(recapitalized)
  for taken in ["perfume", "Stress", " "] {
    let accepted = log.renameItem(cause, to: taken, in: .cause)
    #expect(!accepted)
  }
  #expect(log.items([cause, other], in: .cause).map(\.name) == ["Perfume", "red wine"])
}

@Test func removingACauseKeepsItInPastMigraines() throws {
  var log = MigraineLog()
  let used = try add("Red Wine", in: &log)
  let unused = try add("Perfume", in: &log)
  log.save(migraine(causes: [used]))
  log.removeItem(used, from: .cause)
  log.removeItem(unused, from: .cause)
  #expect(log.customItems(.cause, including: []).isEmpty)
  #expect(log.customItems(.cause, including: [used]).map(\.id) == [used])
  #expect(log.items(log.migraines[0].causeIDs, in: .cause).map(\.name) == ["Red Wine"])
  let restored = log.addItem(named: "red wine", to: .cause)
  #expect(restored == used)
  #expect(log.customItems(.cause, including: []).map(\.id) == [used])
}

@Test func aMigraineIsNotSavedWithACauseThatNoLongerExists() throws {
  var log = MigraineLog()
  let removed = try add("Red Wine", in: &log)
  log.removeItem(removed, from: .cause)
  log.save(migraine(causes: [removed, CommonCause.stress.id]))
  #expect(log.migraines[0].causeIDs == [CommonCause.stress.id])
}

@Test func aRemovedCauseFreesItsNameOnceNoMigraineHasIt() throws {
  var log = MigraineLog()
  let removed = try add("Wine", in: &log)
  let other = try add("Red Wine", in: &log)
  let saved = migraine(causes: [removed])
  log.save(saved)
  log.removeItem(removed, from: .cause)
  let renamedWhileUsed = log.renameItem(other, to: "Wine", in: .cause)
  #expect(!renamedWhileUsed)
  log.deleteMigraine(saved.id)
  let renamedAfterward = log.renameItem(other, to: "Wine", in: .cause)
  #expect(renamedAfterward)
}

@Test func aMedicationTakenInPastMigrainesIsKeptWhenRemoved() throws {
  var log = MigraineLog()
  let taken = try add("Ginger", to: .medication, in: &log)
  let unused = try add("Magnesium", to: .medication, in: &log)
  var saved = migraine()
  saved.doses = [
    Dose(medicationID: taken, time: start, helped: false),
    Dose(medicationID: taken, time: start.addingTimeInterval(3600)),
  ]
  log.save(saved)
  log.removeItem(taken, from: .medication)
  log.removeItem(unused, from: .medication)
  #expect(log.migraines[0].doses == saved.doses)
  #expect(log.items([taken, unused], in: .medication).map(\.name) == ["Ginger"])
  #expect(log.customItems(.medication, including: []).isEmpty)
}

@Test(arguments: [true, false, nil])
func painAfterAndTimeToReliefAreSavedOnlyForADoseThatHelped(helped: Bool?) {
  var log = MigraineLog()
  var saved = migraine()
  saved.doses = [
    Dose(
      medicationID: CommonMedication.sumatriptan.id, time: start, helped: helped,
      painBefore: 6, painAfter: 7, minutesToRelief: 45)
  ]
  log.save(saved)
  let dose = log.migraines[0].doses[0]
  #expect(dose.minutesToRelief == (helped == true ? 45 : nil))
  #expect(dose.painBefore == 6)
  #expect(dose.painAfter == (helped == true ? 7 : nil))
}

@Test func aTreatmentIsLoggedOncePerDayWithoutAMigraine() {
  var log = MigraineLog()
  let day = CalendarDay(year: 2026, month: 12, day: 10)
  let nextDay = CalendarDay(year: 2026, month: 12, day: 11)
  log.logTreatment(CommonMedication.eptinezumab.id, on: day)
  log.logTreatment(CommonMedication.eptinezumab.id, on: day)
  log.logTreatment(CommonMedication.eptinezumab.id, on: nextDay)
  log.logTreatment(ItemID(rawValue: "custom-missing"), on: day)
  #expect(log.treatments(on: day).map(\.medicationID) == [CommonMedication.eptinezumab.id])
  #expect(log.treatmentDays == [day, nextDay])
  #expect(log.days(now: start).isEmpty)
}

@Test func aTreatmentKeepsTheAmountSetForIt() {
  var log = MigraineLog()
  let day = CalendarDay(year: 2026, month: 12, day: 10)
  log.logTreatment(CommonMedication.fremanezumab.id, on: day)
  let amount = DoseAmount(strength: 225, unit: .milligrams, count: 3)
  log.setAmount(amount, ofTreatment: log.treatments[0].id)
  #expect(log.treatments(on: day).map(\.amount) == [amount])
  #expect(amount.total == 675)
}

@Test func aMedicationStartsAtTheAmountLastTaken() {
  func amount(_ strength: Double) -> DoseAmount {
    DoseAmount(strength: strength, unit: .milligrams, count: 2)
  }
  func dose(_ strength: Double?, hoursLater: Double) -> Dose {
    Dose(
      medicationID: CommonMedication.sumatriptan.id,
      time: start.addingTimeInterval(3600 * hoursLater), amount: strength.map(amount))
  }
  let sumatriptan = CommonMedication.sumatriptan.id
  var log = MigraineLog()
  var draft = migraine()
  #expect(log.newDose(of: sumatriptan, in: draft, now: start).amount == nil)

  var latest = migraine()
  latest.doses = [
    dose(37.5, hoursLater: 1), dose(50, hoursLater: 0.5), dose(nil, hoursLater: 2),
  ]
  log.save(latest)
  var loggedLaterButTakenEarlier = migraine()
  loggedLaterButTakenEarlier.doses = [dose(100, hoursLater: -48)]
  log.save(loggedLaterButTakenEarlier)
  #expect(log.newDose(of: sumatriptan, in: draft, now: start).amount == amount(37.5))
  #expect(log.newDose(of: CommonMedication.rizatriptan.id, in: draft, now: start).amount == nil)

  let nextWeek = CalendarDay(start.addingTimeInterval(86400 * 7), in: draft.timeZone)
  log.logTreatment(sumatriptan, on: nextWeek)
  #expect(log.treatments.last?.amount == amount(37.5))
  log.setAmount(amount(25), ofTreatment: log.treatments[0].id)
  #expect(log.newDose(of: sumatriptan, in: draft, now: start).amount == amount(25))
  #expect(log.migraines[0].doses.map(\.amount) == [amount(37.5), amount(50), nil])
  #expect(log.newDose(of: CommonMedication.rizatriptan.id, in: draft, now: start).amount == nil)
  log.deleteTreatment(log.treatments[0].id)

  draft.doses = [dose(50, hoursLater: 3), dose(75, hoursLater: 3)]
  #expect(log.newDose(of: sumatriptan, in: draft, now: start).amount == amount(75))
  latest.doses = []
  #expect(log.newDose(of: sumatriptan, in: latest, now: start).amount == amount(100))
}

@Test func theLastAmountFollowsTheOrderTakenAcrossTimeZones() throws {
  let medication = CommonMedication.sumatriptan.id
  let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))
  let losAngeles = try #require(TimeZone(identifier: "America/Los_Angeles"))
  let taken = CalendarDay(year: 2026, month: 12, day: 10).start(in: tokyo)
  func amount(_ strength: Double) -> DoseAmount {
    DoseAmount(strength: strength, unit: .milligrams)
  }
  func migraine(_ strength: Double, at time: Date, in timeZone: TimeZone) -> Migraine {
    Migraine(
      start: time, timeZone: timeZone,
      doses: [Dose(medicationID: medication, time: time, amount: amount(strength))])
  }
  var log = MigraineLog()
  log.save(migraine(50, at: taken, in: tokyo))
  log.logTreatment(medication, on: CalendarDay(year: 2026, month: 12, day: 10))
  log.setAmount(amount(25), ofTreatment: log.treatments[0].id)
  #expect(log.lastAmount(of: medication) == amount(50))

  log.deleteTreatment(log.treatments[0].id)
  log.save(migraine(100, at: taken.addingTimeInterval(3600 * 5), in: losAngeles))
  #expect(log.lastAmount(of: medication) == amount(100))
}

@Test func aRemovedMedicationKeepsItsNameUntilItsTreatmentsAreDeleted() throws {
  var log = MigraineLog()
  let infusion = try add("Infusion", to: .medication, in: &log)
  log.logTreatment(infusion, on: CalendarDay(year: 2026, month: 12, day: 10))
  log.removeItem(infusion, from: .medication)
  #expect(log.items([infusion], in: .medication).map(\.name) == ["Infusion"])
  log.deleteTreatment(log.treatments[0].id)
  #expect(log.treatments.isEmpty)
  #expect(log.items([infusion], in: .medication).isEmpty)
}

@Test func aCauseAndAMedicationCanShareAName() throws {
  var log = MigraineLog()
  let medication = try add("Caffeine", to: .medication, in: &log)
  #expect(medication != CommonCause.caffeine.id)
  #expect(log.customItems(.cause, including: []).isEmpty)
}

@Test func aNewDoseIsNowWhileStillGoingAndAtTheStartOtherwise() {
  let now = start.addingTimeInterval(86400)
  let medication = ItemID(rawValue: "custom-1")
  var logged = migraine()
  #expect(logged.newDose(of: medication, now: now).time == start)
  logged.end = nil
  #expect(logged.newDose(of: medication, now: now).time == now)
}
