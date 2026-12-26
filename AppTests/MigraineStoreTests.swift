import Foundation
import MigraineTrackerCore
import Testing

@testable import MigraineTracker

@MainActor
struct MigraineStoreTests {
  private let file = MigraineLogFile(
    url: FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json"))

  @Test func changesAreThereTheNextTimeTheAppOpens() throws {
    let store = MigraineStore(file: file)
    store.read()
    let migraine = Migraine(start: .now, timeZone: .current, causeIDs: [CommonCause.stress.id])
    try store.change { $0.save(migraine) }

    let reopened = MigraineStore(file: file)
    reopened.read()
    #expect(reopened.log?.migraines.map(\.id) == [migraine.id])
    #expect(reopened.log == store.log)
  }

  @Test func aLogThatCannotBeReadIsNeverReplaced() throws {
    let damaged = Data("damaged".utf8)
    try damaged.write(to: file.url)
    let store = MigraineStore(file: file)
    store.read()
    #expect(store.log == nil)
    #expect(store.readError != nil)
    #expect(throws: MigraineStore.Failure.logIsNotOpen) {
      try store.change { $0.save(Migraine(start: .now, timeZone: .current)) }
    }
    #expect(try Data(contentsOf: file.url) == damaged)
  }

  @Test func aChangeThatCannotBeSavedIsNotKept() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let store = MigraineStore(file: MigraineLogFile(url: folder.appending(path: "log.json")))
    store.read()
    try Data().write(to: folder)
    #expect(throws: (any Error).self) {
      try store.change { $0.save(Migraine(start: .now, timeZone: .current)) }
    }
    #expect(store.log?.migraines.isEmpty == true)
  }

  @Test func widgetsReloadOnceAChangeIsSaved() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let file = MigraineLogFile(url: folder.appending(path: "log.json"))
    var savedCounts: [Int?] = []
    let store = MigraineStore(
      file: file, reloadWidgets: { savedCounts.append(try? file.read().migraines.count) })
    store.read()
    savedCounts = []
    try store.change { $0.save(Migraine(start: .now, timeZone: .current)) }
    #expect(savedCounts == [1])

    try FileManager.default.removeItem(at: folder)
    try Data().write(to: folder)
    #expect(throws: (any Error).self) {
      try store.change { $0.save(Migraine(start: .now, timeZone: .current)) }
    }
    #expect(savedCounts == [1])
  }

  @Test func siriNamesUpdateOnlyWhenTheItemsToSuggestChange() throws {
    var updates = 0
    let store = MigraineStore(file: file, updateSiriNames: { updates += 1 })
    store.read()
    #expect(updates == 1)
    try store.change { $0.save(Migraine(start: .now, timeZone: .current)) }
    store.read()
    #expect(updates == 1)
    _ = try store.change { $0.addItem(named: "Ginger", to: .medication) }
    #expect(updates == 2)
    try store.change { $0.listsOnlyChosenMedications = true }
    #expect(updates == 3)
  }
}
