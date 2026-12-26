import Foundation
import MigraineTrackerCore
import Testing

private let start = Date(timeIntervalSince1970: 1_796_900_400)

private func amount(
  _ strength: Double, _ unit: DoseAmount.Unit = .milligrams, count: Int = 1
) -> DoseAmount {
  DoseAmount(strength: strength, unit: unit, count: count)
}

/// The amount logged for a medication when this much was said to be taken.
private func logged(
  _ number: Double, _ unit: DoseAmount.Unit?, of medication: ItemID, in log: MigraineLog
) throws -> DoseAmount? {
  var log = log
  let said = try #require(SpokenAmount(number, unit: unit))
  let entry = SpokenEntry(
    loggedAt: start, timeZone: .gmt,
    kind: .medication(SpokenItem(id: medication, name: ""), amount: said, time: start))
  guard case .treatment(let treatment) = try log.add(entry) else { return nil }
  return treatment.amount
}

private func taken(_ medication: ItemID, _ amount: DoseAmount, in log: inout MigraineLog) {
  let end = start.addingTimeInterval(-3600)
  log.save(
    Migraine(
      start: end.addingTimeInterval(-3600), end: end, timeZone: .gmt,
      doses: [Dose(medicationID: medication, time: end, amount: amount)]))
}

@Test(
  arguments: [
    (.sumatriptan, 50, nil, amount(50)),
    (.sumatriptan, 30, .milligrams, amount(10, count: 3)),
    (.sumatriptan, 12, nil, amount(12)),
    (.sumatriptan, 500, nil, amount(500)),
    (.sumatriptan, 2, .tablets, amount(1, .tablets, count: 2)),
    (.dihydroergotamine, 1.45, nil, amount(0.725, count: 2)),
    (.acetaminophenAspirinCaffeine, 2, nil, amount(1, .tablets, count: 2)),
    (.valproate, 250, nil, amount(250)),
  ] as [(CommonMedication, Double, DoseAmount.Unit?, DoseAmount)])
func aSaidAmountIsOnlySplitUpWhenOneStrengthFits(
  medication: CommonMedication, number: Double, unit: DoseAmount.Unit?, expected: DoseAmount
) throws {
  #expect(try logged(number, unit, of: medication.id, in: MigraineLog()) == expected)
}

@Test func asMuchAsLastTimeIsTakenTheSameWay() throws {
  let sumatriptan = CommonMedication.sumatriptan.id
  var log = MigraineLog()
  taken(sumatriptan, amount(50, count: 2), in: &log)
  #expect(try logged(100, nil, of: sumatriptan, in: log) == amount(50, count: 2))
  #expect(try logged(50, nil, of: sumatriptan, in: log) == amount(50))
  #expect(try logged(100, .units, of: sumatriptan, in: log) == amount(100, .units))
}

@Test func aNumberWithoutAKnownUnitLeavesTheAmountEmpty() throws {
  var log = MigraineLog()
  let ginger = try add("Ginger", to: .medication, in: &log)
  #expect(try logged(7, nil, of: ginger, in: log) == nil)
  #expect(try logged(7, .milligrams, of: ginger, in: log) == amount(7))
  taken(ginger, amount(5), in: &log)
  #expect(try logged(7, nil, of: ginger, in: log) == amount(7))
}

@Test(arguments: [0, -1, .infinity, .nan]) func onlyANumberAboveZeroIsAnAmount(number: Double) {
  #expect(SpokenAmount(number) == nil)
}
