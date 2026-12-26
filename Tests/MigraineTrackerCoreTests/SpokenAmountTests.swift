import MigraineTrackerCore
import Testing

private func amount(
  _ strength: Double, _ unit: DoseAmount.Unit = .milligrams, count: Int = 1
) -> DoseAmount {
  DoseAmount(strength: strength, unit: unit, count: count)
}

@Test(
  arguments: [
    (CommonMedication.sumatriptan, 50, nil, .amount(amount(50))),
    (.sumatriptan, 30, .milligrams, .amount(amount(10, count: 3))),
    (
      .sumatriptan, 12, nil,
      .choices([amount(6, count: 2), amount(4, count: 3), amount(3, count: 4)])
    ),
    (.sumatriptan, 500, nil, .unlisted(amount(500))),
    (.sumatriptan, 2, .tablets, .unlisted(amount(1, .tablets, count: 2))),
    (.dihydroergotamine, 1.45, nil, .amount(amount(0.725, count: 2))),
    (.acetaminophenAspirinCaffeine, 2, nil, .amount(amount(1, .tablets, count: 2))),
    (.valproate, 250, nil, .unlisted(amount(250))),
  ] as [(CommonMedication, Double, DoseAmount.Unit?, SpokenAmount)])
func aSpokenNumberIsMatchedToTheListedStrengths(
  medication: CommonMedication, number: Double, unit: DoseAmount.Unit?, expected: SpokenAmount
) {
  #expect(SpokenAmount(number, unit: unit, of: medication.id, lastAmount: nil) == expected)
}

@Test func theSameTotalAsLastTimeIsTakenTheSameWay() {
  let last = amount(50, count: 2)
  let sumatriptan = CommonMedication.sumatriptan.id
  #expect(SpokenAmount(100, unit: nil, of: sumatriptan, lastAmount: last) == .amount(last))
  #expect(SpokenAmount(50, unit: nil, of: sumatriptan, lastAmount: last) == .amount(amount(50)))
  #expect(
    SpokenAmount(100, unit: .units, of: sumatriptan, lastAmount: last)
      == .unlisted(amount(100, .units)))
}

@Test func aMedicationWithoutAListTakesWhatWasSaid() {
  let own = ItemID(rawValue: "custom-1")
  #expect(SpokenAmount(7, unit: .milligrams, of: own, lastAmount: nil) == .amount(amount(7)))
  #expect(
    SpokenAmount(2, unit: .tablets, of: nil, lastAmount: nil)
      == .amount(amount(1, .tablets, count: 2)))
  #expect(SpokenAmount(7, unit: nil, of: own, lastAmount: nil) == .needsUnit)
  #expect(SpokenAmount(7, unit: nil, of: own, lastAmount: amount(7)) == .amount(amount(7)))
}
