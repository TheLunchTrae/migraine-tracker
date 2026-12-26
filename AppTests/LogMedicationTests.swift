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

  private func logged(asSaid name: String, to store: MigraineStore) throws -> Treatment? {
    let found = try #require(store.siriItems(matching: name, in: .medication).only)
    let saved = try #require(store.siriItems(for: [found.id], in: .medication).only)
    #expect(saved == found)
    _ = try SpokenMedication(saved.item, dose: saved.amount, now: now, timeZone: .gmt)
      .log(in: store)
    return store.log?.treatments.last
  }

  @Test(
    arguments: [
      ("sumatriptan 50 mg", .sumatriptan, 50), ("Imitrex 50 milligrams", .sumatriptan, 50),
      ("50mg of Imitrex", .sumatriptan, 50), ("Sumatriptan 50", .sumatriptan, 50),
      ("sumatriptan 75 mg", .sumatriptan, 75), ("Nurtec 75 mg", .rimegepant, 75),
      ("Excedrin 2 tablets", .acetaminophenAspirinCaffeine, 2),
      ("Imitrex", .sumatriptan, 25), ("DHE 45", .dihydroergotamine, nil),
    ] as [(String, CommonMedication, Double?)])
  func aDoseCanBeSaidWithTheMedication(
    name: String, medication: CommonMedication, total: Double?
  ) throws {
    let store = self.store()
    _ = try say(sumatriptan, 25, hoursAgo: 48, to: store)
    let treatment = try #require(try logged(asSaid: name, to: store))
    #expect(treatment.medicationID == medication.id)
    #expect(treatment.amount?.total == total)
  }

  @Test func aDoseCanBeSaidWithAMedicationSomeoneAdded() throws {
    let store = self.store()
    store.read()
    let id = try #require(try store.change { $0.addItem(named: "Ginger", to: .medication) })
    let treatment = try logged(asSaid: "5 mg of ginger", to: store)
    #expect(treatment?.medicationID == id)
    #expect(treatment?.amount == DoseAmount(strength: 5, unit: .milligrams))
  }

  @Test func anUnknownMedicationIsAskedAboutWithoutItsDose() throws {
    let found = store().siriItems(matching: "Ginger 5 mg", in: .medication)
    #expect(found.map(\.item) == [SpokenItem(name: "Ginger")])
    #expect(found.map(\.amount) == [SpokenAmount(5, unit: .milligrams)])
  }

  @Test func everyDoseSiriIsOfferedIsFoundByEachOfItsNames() {
    let store = self.store()
    for item in store.suggestedSiriItems(.medication) where item.amount != nil {
      for name in [item.title] + item.synonyms {
        #expect(store.siriItems(matching: name, in: .medication).map(\.id) == [item.id])
      }
    }
  }

  @Test func anAmountSetBesideADoseCountsTabletsOrReplacesIt() throws {
    func amount(_ amount: Double, _ unit: DoseAmount.Unit?) throws -> SpokenAmount? {
      try SpokenMedication(
        sumatriptan, dose: SpokenAmount(50, unit: .milligrams), amount: amount, unit: unit,
        now: now, timeZone: .gmt
      ).amount
    }
    #expect(try amount(2, .tablets) == SpokenAmount(100, unit: .milligrams))
    #expect(try amount(25, .milligrams) == SpokenAmount(25, unit: .milligrams))
    #expect(throws: SiriFailure.amountNeedsUnit) { try amount(2, nil) }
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
