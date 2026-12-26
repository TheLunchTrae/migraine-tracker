import Foundation
import MigraineTrackerCore
import Testing

private func listed(
  in log: MigraineLog, including selected: Set<ItemID> = [], matching search: String = ""
) -> Set<ItemID> {
  Set(
    CommonMedication.Group.allCases.flatMap {
      log.medications(in: $0, including: selected, matching: search).map(\.id)
    })
}

private let everyMedication = Set(CommonMedication.allCases.map(\.id))

@Test func everyMedicationIsListedUntilSomeoneChooses() {
  var log = MigraineLog()
  #expect(listed(in: log) == everyMedication)
  log.listsOnlyChosenMedications = true
  #expect(listed(in: log).isEmpty)
  log.chosenMedicationIDs = [CommonMedication.sumatriptan.id, CommonMedication.naproxen.id]
  #expect(
    listed(in: log) == [CommonMedication.sumatriptan.id, CommonMedication.naproxen.id])
}

@Test func listingEveryMedicationAgainKeepsTheChoice() {
  var log = MigraineLog()
  log.listsOnlyChosenMedications = true
  log.chosenMedicationIDs = [CommonMedication.sumatriptan.id]
  log.listsOnlyChosenMedications = false
  #expect(listed(in: log) == everyMedication)
  log.listsOnlyChosenMedications = true
  #expect(listed(in: log) == [CommonMedication.sumatriptan.id])
}

@Test func aSearchFindsMedicationsThatAreNotListed() {
  var log = MigraineLog()
  log.listsOnlyChosenMedications = true
  log.chosenMedicationIDs = [CommonMedication.sumatriptan.id]
  #expect(listed(in: log, matching: "napro") == [CommonMedication.naproxen.id])
  #expect(listed(in: log, matching: "  ") == [CommonMedication.sumatriptan.id])
}

@Test func medicationsThatAreNotListedStayInMigrainesAndTreatments() throws {
  var log = MigraineLog()
  log.listsOnlyChosenMedications = true
  log.chosenMedicationIDs = [CommonMedication.sumatriptan.id]
  let naproxen = CommonMedication.naproxen.id
  let day = CalendarDay(year: 2026, month: 12, day: 10)
  var migraine = Migraine(
    start: .now, timeZone: .gmt, doses: [Dose(medicationID: naproxen, time: .now)])
  log.save(migraine)
  log.logTreatment(naproxen, on: day)
  migraine.painLevel = 4
  log.save(migraine)
  let saved = try #require(log.migraines.first)
  #expect(saved.painLevel == 4)
  #expect(saved.doses.map(\.medicationID) == [naproxen])
  #expect(log.treatments(on: day).map(\.medicationID) == [naproxen])
  #expect(log.items([naproxen], in: .medication).map(\.name) == ["Naproxen"])
  #expect(listed(in: log, including: [naproxen]) == [CommonMedication.sumatriptan.id, naproxen])
  #expect(log.chosenMedicationIDs == [CommonMedication.sumatriptan.id])
}

@Test func addingACommonMedicationByNameListsIt() throws {
  var log = MigraineLog()
  let sumatriptan = try add("Sumatriptan", to: .medication, in: &log)
  #expect(log.chosenMedicationIDs.isEmpty)
  log.listsOnlyChosenMedications = true
  let naproxen = try add("naproxen", to: .medication, in: &log)
  #expect(listed(in: log) == [naproxen])
  #expect(!listed(in: log).contains(sumatriptan))
}

@Test func medicationsSomeoneAddedAreAlwaysListed() throws {
  var log = MigraineLog()
  log.listsOnlyChosenMedications = true
  let ginger = try add("Ginger", to: .medication, in: &log)
  #expect(log.customItems(.medication, including: []).map(\.id) == [ginger])
}
