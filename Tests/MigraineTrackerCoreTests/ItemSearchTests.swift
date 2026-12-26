import MigraineTrackerCore
import Testing

@Test(arguments: ["aspirin", "ASPIRIN", " aspirin ", "áspirin"])
func aSearchFindsEveryNameContainingIt(search: String) {
  let found = ItemKind.medication.builtInItems.matching(search)
  #expect(
    Set(found.map(\.id)) == [
      CommonMedication.aspirin.id, CommonMedication.acetaminophenAspirinCaffeine.id,
    ])
}

@Test(arguments: ["cafe au", "CAFÉ  AU", "au lait "])
func aSearchFindsItemsSomeoneAdded(search: String) throws {
  var log = MigraineLog()
  let coffee = try add("Café au Lait", in: &log)
  _ = try add("Perfume", in: &log)
  #expect(log.customItems(.cause, including: []).matching(search).map(\.id) == [coffee])
}

@Test func aBlankSearchKeepsEveryItemInOrder() {
  let causes = ItemKind.cause.builtInItems
  #expect(causes.matching("") == causes)
  #expect(causes.matching("  ") == causes)
}

@Test func aSearchThatMatchesNothingFindsNoItems() {
  #expect(ItemKind.cause.builtInItems.matching("perfume").isEmpty)
}

@Test(arguments: [
  ("Imitrex", CommonMedication.sumatriptan, "Imitrex"),
  (" nurtec ", .rimegepant, "Nurtec ODT"),
  ("excedrin", .acetaminophenAspirinCaffeine, "Excedrin Migraine"),
])
func aBrandNameFindsItsMedication(
  search: String, medication: CommonMedication, brandName: String
) {
  let found = ItemKind.medication.builtInItems.matching(search)
  #expect(found.map(\.id) == [medication.id])
  #expect(found.map(\.name) == [medication.name])
  #expect(found.map { $0.brandName(matching: search) } == [brandName])
}

@Test(arguments: ["Treximet", "Excedrin Tension Headache", "Advil PM"])
func aBrandWithOtherIngredientsFindsNoMedication(search: String) {
  #expect(ItemKind.medication.builtInItems.matching(search).isEmpty)
}

@Test(arguments: ["", "aspirin"])
func noBrandIsGivenWhenTheNameItselfMatches(search: String) {
  let found = ItemKind.medication.builtInItems.matching(search)
  #expect(!found.isEmpty)
  #expect(found.allSatisfy { $0.brandName(matching: search) == nil })
}

@Test func someoneCanStillAddTheirOwnItemNamedAfterABrand() throws {
  var log = MigraineLog()
  let own = try add("Imitrex", to: .medication, in: &log)
  #expect(own != CommonMedication.sumatriptan.id)
  let found = log.customItems(.medication, including: []).matching("imitrex")
  #expect(found.map(\.id) == [own])
  #expect(found.map { $0.brandName(matching: "imitrex") } == [nil])
}
