import Foundation
import MigraineTrackerCore
import Testing

@testable import MigraineTracker

@MainActor
struct LogMedicationTests {
  private let file = MigraineLogFile(
    url: FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString)/log.json"))
  private let now = Date(timeIntervalSince1970: 1_796_900_400)
  private let sumatriptan = SpokenItem(id: CommonMedication.sumatriptan.id, name: "Sumatriptan")
  private let last = DoseAmount(strength: 50, unit: .milligrams, count: 2)

  private func store(isLocked: Bool = false) -> MigraineStore {
    MigraineStore(file: file, isProtectedDataAvailable: { !isLocked })
  }

  private func say(
    _ item: SpokenItem, _ amount: Double? = nil, _ unit: DoseAmount.Unit? = nil,
    hoursAgo: Double = 0, to store: MigraineStore
  ) throws -> String {
    try SpokenMedication(
      item, amount: amount, unit: unit, time: now.addingTimeInterval(-hoursAgo * 3600), now: now,
      timeZone: .gmt
    ).log(in: store)
  }

  @Test func siriSaysTheAmountThatWasSaved() throws {
    let store = self.store()
    #expect(try say(sumatriptan, 100, hoursAgo: 48, to: store).contains("100 mg"))
    let id = try #require(store.log?.treatments.first?.id)
    try store.change { $0.setAmount(last, ofTreatment: id) }

    #expect(try say(sumatriptan, hoursAgo: 24, to: store).contains(last.text))
    #expect(try say(sumatriptan, 25, to: store).contains("25 mg"))
    #expect(
      store.log?.treatments.map(\.amount)
        == [last, last, DoseAmount(strength: 25, unit: .milligrams)])
  }

  @Test(arguments: [
    "sumatriptan 50 mg", "Imitrex 50 milligrams", "50mg of sumatriptan",
  ])
  func aListedDoseCanBeSaidWithTheMedication(name: String) throws {
    let store = self.store()
    let item = try #require(store.siriItems(matching: name, in: .medication).only)
    #expect(item.item == sumatriptan)
    #expect(item.amount == DoseAmount(strength: 50, unit: .milligrams))
    #expect(store.siriItems(for: [item.id], in: .medication) == [item])
  }

  @Test func aMedicationSaidWithoutADoseHasNone() throws {
    let item = try #require(store().siriItems(matching: "Imitrex", in: .medication).only)
    #expect(item.item == sumatriptan)
    #expect(item.amount == nil)
  }

  /// Apple allows an app 1,000 phrases, counting each value one can include.
  @Test func whatSiriIsOfferedStaysWithinApplesLimit() {
    let medications = store().suggestedSiriItems(.medication).map { 1 + $0.synonyms.count }
    #expect(medications.reduce(0, +) <= 940)
  }

  @Test func aMedicationTakenDuringAMigraineIsLoggedWithIt() throws {
    let store = self.store()
    store.read()
    try store.change {
      $0.save(Migraine(start: now.addingTimeInterval(-7200), timeZone: .gmt))
    }
    let reply = try say(sumatriptan, 50, hoursAgo: 1, to: store)
    #expect(reply.contains("migraine"))
    #expect(store.log?.migraines.first?.doses.map(\.time) == [now.addingTimeInterval(-3600)])
  }

  @Test func siriMentionsAMedicationAlreadyLoggedThatDay() throws {
    let store = self.store()
    #expect(try !say(sumatriptan, hoursAgo: 24, to: store).contains("already"))
    #expect(try !say(sumatriptan, to: store).contains("already"))
    #expect(try say(sumatriptan, to: store).contains("already"))
    #expect(store.log?.treatments.count == 3)
  }

  @Test func aLockedPhoneRepeatsOnlyWhatWasSaid() throws {
    let unlocked = self.store()
    _ = try say(sumatriptan, 100, to: unlocked)
    let id = try #require(unlocked.log?.treatments.first?.id)
    try unlocked.change { $0.setAmount(last, ofTreatment: id) }

    let locked = store(isLocked: true)
    let withoutAmount = try say(sumatriptan, to: locked)
    #expect(withoutAmount.contains("Sumatriptan"))
    #expect(!withoutAmount.contains("mg"))
    #expect(!withoutAmount.contains("already"))
    let withAmount = try say(sumatriptan, 100, .milligrams, to: locked)
    #expect(withAmount.contains("100 mg"))
    #expect(!withAmount.contains(last.text))

    unlocked.read()
    #expect(unlocked.log?.treatments.map(\.amount) == [last, last, last])
  }

  @Test func anUnknownMedicationIsKeptForTheAppToAskAbout() throws {
    let store = self.store()
    let reply = try say(SpokenItem(name: "Ginger"), 2, .tablets, to: store)
    #expect(reply.contains("Ginger"))
    #expect(reply.contains("2 tablets"))
    #expect(reply.contains("ask"))
    #expect(store.log?.treatments.isEmpty == true)
    #expect(store.problems.count == 1)
  }

  @Test func siriSaysWhenAnAmountWithoutAUnitWasLeftOut() throws {
    let store = self.store()
    store.read()
    let id = try #require(try store.change { $0.addItem(named: "Ginger", to: .medication) })
    let reply = try say(SpokenItem(id: id, name: "Ginger"), 7, to: store)
    #expect(reply.contains("unit"))
    #expect(store.log?.treatments.map(\.amount) == [nil])
  }

  @Test func whatCannotBeTrueIsNotLogged() {
    #expect(throws: SiriFailure.amountNotAboveZero) {
      try SpokenMedication(sumatriptan, amount: 0, now: now, timeZone: .gmt)
    }
    #expect(throws: SiriFailure.inFuture) {
      try say(sumatriptan, hoursAgo: -1, to: store())
    }
  }

  @Test func siriSaysSoWhenNothingCouldBeSaved() throws {
    let folder = file.url.deletingLastPathComponent()
    try Data().write(to: folder)
    #expect(throws: SiriFailure.notSaved) {
      try say(sumatriptan, to: store(isLocked: true))
    }
  }
}

extension Array {
  fileprivate var only: Element? { count == 1 ? self[0] : nil }
}
