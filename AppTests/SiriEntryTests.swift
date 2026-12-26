import Foundation
import MigraineTrackerCore
import Testing

@testable import MigraineTracker

@MainActor
struct SiriEntryTests {
  private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  private let start = Date(timeIntervalSince1970: 1_796_900_400)
  private let ginger = SpokenItem(name: "Ginger")

  private var file: MigraineLogFile { MigraineLogFile(url: folder.appending(path: "log.json")) }
  private var waiting: WaitingEntries { WaitingEntries(beside: file) }

  private func store(isLocked: Bool = false) -> MigraineStore {
    MigraineStore(file: file, isProtectedDataAvailable: { !isLocked })
  }

  private func entry(_ kind: SpokenEntry.Kind) -> SpokenEntry {
    SpokenEntry(loggedAt: start, timeZone: .gmt, kind: kind)
  }

  /// Makes saving the log fail while it can still be read and entries can still wait.
  private func blockSaving() throws {
    try FileManager.default.createDirectory(at: waiting.folder, withIntermediateDirectories: true)
    try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder.path)
  }

  private func allowSaving() throws {
    try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
  }

  @Test func siriLogsStraightAwayWhileTheLogCanBeOpened() throws {
    let store = self.store()
    let outcome = try store.add(entry(.migraine(causes: [])))
    let migraine = try #require(store.log?.migraines.first)
    #expect(outcome == .added(.migraine(migraine)))
    #expect(try file.read() == store.log)
    #expect(waiting.isEmpty)
  }

  @Test func whatSiriHearsWhileLockedIsAddedOnceTheAppOpens() throws {
    let store = MigraineStore(file: file, isProtectedDataAvailable: { false })
    store.read()
    let migraine = entry(.migraine(causes: []))
    #expect(try store.add(migraine) == .waiting)
    #expect(store.readableLog() == nil)
    #expect(store.log?.migraines.isEmpty == true)

    store.read()
    #expect(store.log?.migraines.map(\.id) == [migraine.id])
    #expect(try file.read() == store.log)
    #expect(waiting.isEmpty)
  }

  @Test func waitingEntriesAreKeptUntilTheLogIsSaved() throws {
    let migraine = entry(.migraine(causes: []))
    _ = try store(isLocked: true).add(migraine)
    try blockSaving()
    defer { try? allowSaving() }
    let store = self.store()
    store.read()
    #expect(store.log == MigraineLog())
    #expect(waiting.read() == [migraine])

    let end = entry(.endMigraine(at: start.addingTimeInterval(3600)))
    #expect(try store.add(end) == .waiting)
    let another = entry(.migraine(causes: []))
    #expect(try store.add(another) == .waiting)
    try allowSaving()
    store.read()
    #expect(Set(store.log?.migraines.map(\.id) ?? []) == [migraine.id, another.id])
    #expect(store.log?.migraines.count { $0.end == nil } == 1)
    #expect(waiting.isEmpty)
  }

  @Test func anEntryThatCannotBeKeptAnywhereIsReported() throws {
    try Data().write(to: folder)
    #expect(throws: (any Error).self) {
      _ = try store(isLocked: true).add(entry(.migraine(causes: [])))
    }
  }

  @Test func addingAnUnknownMedicationLogsTheEntryThatNamedIt() throws {
    let taken = entry(.medication(ginger, time: start))
    _ = try store(isLocked: true).add(taken)
    let store = self.store()
    store.read()
    let problem = try #require(store.problems.first)
    #expect(problem.reason == .unknownName(ginger, .medication))
    #expect(waiting.read() == [taken])

    try store.addItem(for: problem)
    #expect(store.log?.customItems(.medication, including: []).map(\.name) == ["Ginger"])
    #expect(store.log?.treatments.map(\.id) == [taken.id])
    #expect(store.problems.isEmpty)
    #expect(waiting.isEmpty)
  }

  @Test func aNameSiriDoesNotKnowIsKeptForTheAppToAskAbout() throws {
    let store = self.store()
    let taken = entry(.medication(ginger, time: start))
    #expect(try store.add(taken) == .waiting)
    #expect(store.problems.map(\.id) == [taken.id])
    #expect(waiting.read() == [taken])
  }

  @Test func nothingIsKeptWhenNoMigraineCanEnd() throws {
    let store = self.store()
    #expect(try store.add(entry(.endMigraine(at: start))) == .noMigraineToEnd)
    #expect(waiting.isEmpty)

    let taken = entry(.medication(ginger, time: start))
    #expect(try store.add(taken) == .waiting)
    #expect(try store.add(entry(.endMigraine(at: start))) == .noMigraineToEnd)
    #expect(waiting.read() == [taken])
  }

  @Test(arguments: [false, true])
  func leavingOutACauseLogsTheMigraineAndWhatWaitedForIt(wasLocked: Bool) throws {
    let migraine = entry(.migraine(causes: [ginger]))
    let sumatriptan = SpokenItem(id: CommonMedication.sumatriptan.id, name: "Sumatriptan")
    let taken = entry(.medication(sumatriptan, time: start.addingTimeInterval(600)))
    let end = entry(.endMigraine(at: start.addingTimeInterval(3600)))
    let earlier = Migraine(start: start.addingTimeInterval(-86400), timeZone: .gmt)
    let store = self.store()
    store.read()
    try store.change { $0.save(earlier) }
    let hearing = wasLocked ? self.store(isLocked: true) : store
    for entry in [migraine, taken, end] { #expect(try hearing.add(entry) == .waiting) }
    store.read()
    #expect(store.problems.map(\.id) == [migraine.id])

    try store.leaveOut(try #require(store.problems.first))
    let saved = try #require(store.log?.migraines.first { $0.id == migraine.id })
    #expect(saved.causeIDs.isEmpty)
    #expect(saved.doses.map(\.id) == [taken.id])
    #expect(store.log?.migraines.first { $0.id == earlier.id }?.end == nil)
    #expect(saved.end == start.addingTimeInterval(3600))
    #expect(store.problems.isEmpty)
    #expect(waiting.isEmpty)
  }

  @Test func anEntryWithNothingLeftToLogIsDiscarded() throws {
    _ = try store(isLocked: true).add(entry(.endMigraine(at: start)))
    let store = self.store()
    store.read()
    let problem = try #require(store.problems.first)
    #expect(problem.reason == .noMigraineToEnd)
    try store.leaveOut(problem)
    #expect(store.problems.isEmpty)
    #expect(waiting.isEmpty)
  }

  @Test func siriFindsWhatSomeoneAddedOnlyWhileUnlockedAndNeverSuggestsIt() throws {
    let unlocked = self.store()
    unlocked.read()
    let id = try #require(try unlocked.change { $0.addItem(named: "Ginger", to: .medication) })
    let known = SpokenItem(id: id, name: "Ginger")
    #expect(unlocked.siriItems(matching: "ginger", in: .medication).map(\.item) == [known])
    #expect(
      unlocked.siriItems(matching: "triptan", in: .medication).map(\.item)
        == [SpokenItem(name: "triptan")])
    #expect(
      unlocked.siriItems(matching: "gin", in: .medication).map(\.item)
        == [known, SpokenItem(name: "gin")])
    try unlocked.change {
      $0.listsOnlyChosenMedications = true
      $0.chosenMedicationIDs = [CommonMedication.sumatriptan.id]
    }
    #expect(
      Set(unlocked.suggestedSiriItems(.medication).map(\.item.id))
        == Set(ItemKind.medication.builtInItems.map(\.id)))

    let locked = MigraineStore(file: file, isProtectedDataAvailable: { false })
    locked.read()
    #expect(
      locked.siriItems(matching: "ginger", in: .medication).map(\.item)
        == [SpokenItem(name: "ginger")])
    #expect(
      locked.siriItems(matching: "Imitrex", in: .medication).map(\.item.id)
        == [CommonMedication.sumatriptan.id])
    #expect(
      locked.siriItems(for: [known.identifier], in: .medication).map(\.item) == [known])
  }

  @Test func aRenamedItemKeepsTheIdentifierAShortcutSaved() throws {
    let store = self.store()
    store.read()
    let id = try #require(try store.change { $0.addItem(named: "Ginger", to: .medication) })
    let saved = SpokenItem(id: id, name: "Ginger").identifier
    _ = try store.change { $0.renameItem(id, to: "Ginger Tea", in: .medication) }
    let items = store.siriItems(for: [saved], in: .medication)
    #expect(items.map(\.id) == [saved])
    #expect(items.map(\.item) == [SpokenItem(id: id, name: "Ginger Tea")])
  }
}
