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
