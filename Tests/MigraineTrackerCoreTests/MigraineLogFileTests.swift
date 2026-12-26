import Foundation
import MigraineTrackerCore
import Testing

private func withFile(_ body: (MigraineLogFile) throws -> Void) throws {
  let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: folder) }
  try body(MigraineLogFile(url: folder.appending(path: "Log/MigraineLog.json")))
}

@Test func aSavedLogReadsBackTheSame() throws {
  try withFile { file in
    #expect(try file.read() == MigraineLog())
    var log = MigraineLog()
    let used = try add("Red Wine", in: &log)
    log.save(
      Migraine(start: .now, timeZone: .gmt, painLevel: 7, causeIDs: [used, CommonCause.stress.id]))
    log.save(
      Migraine(start: .now.addingTimeInterval(-7200.5), end: .now, timeZone: .gmt))
    log.removeItem(used, from: .cause)
    let medication = try add("Ibuprofen", to: .medication, in: &log)
    log.save(
      Migraine(
        start: .now, timeZone: .gmt,
        doses: [
          Dose(
            medicationID: medication, time: .now,
            amount: DoseAmount(strength: 37.5, unit: .milligrams, count: 2))
        ]))
    log.logTreatment(medication, on: CalendarDay(year: 2026, month: 12, day: 10))
    log.listsOnlyChosenMedications = true
    log.chosenMedicationIDs = [CommonMedication.sumatriptan.id]
    try file.write(log)
    #expect(try file.read() == log)
  }
}

/// A log written by version 1 of the file, which every later version has to read.
@Test func theFirstVersionOfTheFileStillReads() throws {
  try withFile { file in
    let saved = """
      {"version":1,"log":{"migraines":[{"id":"5E0F4A52-6E0B-4B0E-9C63-0C7F4B0E1A11",\
      "start":"2026-12-10T20:00:00Z","end":"2026-12-10T22:00:00Z",\
      "timeZoneIdentifier":"America/New_York","causeIDs":["poor-sleep","custom-1"],\
      "doses":[{"id":"0B9D7C1E-52E4-4E0C-8E43-6F0B5D1F7A22","medicationID":"custom-2",\
      "time":"2026-12-10T20:30:00Z","helped":true}]}],\
      "treatments":[{"id":"7A1C2B64-93D5-4C57-8A0E-2D3E4F5A6B70","medicationID":"eptinezumab",\
      "day":{"year":2026,"month":12,"day":1}}],\
      "customCauses":[{"id":"custom-1","name":"Red Wine","isHidden":true}],\
      "medications":[{"id":"custom-2","name":"Ibuprofen","isHidden":false}]}}
      """
    try file.write(MigraineLog())
    try Data(saved.utf8).write(to: file.url)
    let log = try file.read()
    let migraine = try #require(log.migraines.first)
    #expect(migraine.end == migraine.start.addingTimeInterval(7200))
    #expect(migraine.painLevel == nil)
    #expect(migraine.doses.map(\.helped) == [true])
    #expect(migraine.timeZone.identifier == "America/New_York")
    #expect(log.items(migraine.causeIDs, in: .cause).map(\.name) == ["Poor Sleep", "Red Wine"])
    #expect(log.treatmentDays == [CalendarDay(year: 2026, month: 12, day: 1)])
    #expect(!log.listsOnlyChosenMedications)
    #expect(log.chosenMedicationIDs.isEmpty)
  }
}

/// The choice was added to version 1 of the file under these names.
@Test func theSavedChoiceOfMedicationsStillReads() throws {
  try withFile { file in
    let saved = """
      {"version":1,"log":{"migraines":[],"treatments":[],"customCauses":[],"medications":[],\
      "listedMedications":{"onlyChosen":true,"chosenIDs":["sumatriptan"]}}}
      """
    try file.write(MigraineLog())
    try Data(saved.utf8).write(to: file.url)
    let log = try file.read()
    #expect(log.listsOnlyChosenMedications)
    #expect(log.chosenMedicationIDs == [CommonMedication.sumatriptan.id])
  }
}

@Test(arguments: ["", "not a log", #"{"version":1}"#])
func aDamagedFileFailsToRead(contents: String) throws {
  try withFile { file in
    try file.write(MigraineLog())
    try Data(contents.utf8).write(to: file.url)
    #expect(throws: (any Error).self) { try file.read() }
  }
}

@Test func aFileFromANewerVersionFailsToRead() throws {
  try withFile { file in
    try file.write(MigraineLog())
    try Data(#"{"version":2,"entries":[]}"#.utf8).write(to: file.url)
    #expect(throws: MigraineLogFile.Failure.savedByNewerVersion) { try file.read() }
  }
}
