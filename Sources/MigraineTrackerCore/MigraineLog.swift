import Foundation

public struct MigraineLog: Codable, Equatable, Sendable {
  public private(set) var migraines: [Migraine] = []
  public internal(set) var treatments: [Treatment] = []
  private var customCauses: [CustomItem] = []
  private var medications: [CustomItem] = []
  /// Optional so that logs saved without it still open.
  private var listedMedications: ListedMedications?

  public init() {}

  public func days(now: Date) -> Set<CalendarDay> {
    Set(migraines.flatMap { $0.days(now: now) })
  }

  public func migraines(on day: CalendarDay, now: Date) -> [Migraine] {
    migraines.filter { $0.days(now: now).contains(day) }.sorted { $0.start < $1.start }
  }

  /// Adds the migraine, or replaces the one with its ID.
  public mutating func save(_ migraine: Migraine) {
    var saved = migraine.wholeMinutes
    saved.causeIDs = saved.causeIDs.filter { item($0, in: .cause) != nil }
    saved.doses = saved.doses.filter { item($0.medicationID, in: .medication) != nil }
    let replacedDoses = migraines.first { $0.id == saved.id }?.doses ?? []
    for index in saved.doses.indices where saved.doses[index].helped != true {
      // Early test builds saved the pain after any dose. Those ratings stay in the log.
      let replacedDose = replacedDoses.first { $0.id == saved.doses[index].id }
      saved.doses[index].painAfter = replacedDose?.helped == true ? nil : replacedDose?.painAfter
      saved.doses[index].minutesToRelief = nil
    }
    if let index = migraines.firstIndex(where: { $0.id == saved.id }) {
      migraines[index] = saved
    } else {
      migraines.append(saved)
    }
    forgetUnusedHiddenItems()
  }

  /// Saves an edited migraine, keeping what Siri logged for it while it was being edited.
  public mutating func save(_ migraine: Migraine, editedFrom original: Migraine) {
    var merged = migraine
    if let saved = migraines.first(where: { $0.id == migraine.id }) {
      let editedIDs = Set((original.doses + migraine.doses).map(\.id))
      merged.doses += saved.doses.filter { !editedIDs.contains($0.id) }
      if migraine.end == original.end {
        merged.end = saved.end
        merged.endedByEntryID = saved.endedByEntryID
        // The start may have been moved past the end that Siri logged.
        if !merged.hasValidTimes { merged.end = migraine.end }
      }
      if migraine.painLevel == original.painLevel { merged.painLevel = saved.painLevel }
    }
    save(merged)
  }

  public mutating func deleteMigraine(_ id: Migraine.ID) {
    migraines.removeAll { $0.id == id }
    forgetUnusedHiddenItems()
  }

  public var treatmentDays: Set<CalendarDay> {
    Set(treatments.map(\.day))
  }

  public func treatments(on day: CalendarDay) -> [Treatment] {
    treatments.filter { $0.day == day }
  }

  /// The amount from the last time the medication was taken with one, by when it was taken rather
  /// than when it was logged. A `draft` stands in for its saved migraine. With a `moment`, only what
  /// was taken before it counts, including any treatment on its day, since treatments have no time.
  public func lastAmount(
    of medicationID: ItemID, draft: Migraine? = nil,
    before moment: (time: Date, timeZone: TimeZone)? = nil
  ) -> DoseAmount? {
    var lastDose: (time: Date, day: CalendarDay, amount: DoseAmount)?
    for migraine in migraines.filter({ $0.id != draft?.id }) + [draft].compactMap(\.self) {
      for dose in migraine.doses where dose.medicationID == medicationID {
        // Doses added to a finished migraine all start at the same time, so the last one wins.
        guard let amount = dose.amount, dose.time >= lastDose?.time ?? .distantPast,
          dose.time < moment?.time ?? .distantFuture
        else { continue }
        lastDose = (dose.time, CalendarDay(dose.time, in: migraine.timeZone), amount)
      }
    }
    let lastDay = moment.map { CalendarDay($0.time, in: $0.timeZone) }
    let earlierTreatments = treatments.filter {
      $0.medicationID == medicationID && $0.amount != nil && $0.day <= lastDay ?? $0.day
    }
    let lastTreatment = earlierTreatments.last {
      $0.day == earlierTreatments.map(\.day).max()
    }
    guard let lastDose else { return lastTreatment?.amount }
    // A treatment has no time, so a dose on the same day counts as the later one.
    guard let lastTreatment, lastTreatment.day > lastDose.day else { return lastDose.amount }
    return lastTreatment.amount
  }

  /// A dose to add to a migraine that is still being edited, with the last amount taken.
  public func newDose(of medicationID: ItemID, in draft: Migraine, now: Date) -> Dose {
    var dose = draft.newDose(of: medicationID, now: now)
    dose.amount = lastAmount(of: medicationID, draft: draft)
    return dose
  }

  /// Starts with the last amount taken. Does nothing when the medication is already logged for the
  /// day.
  public mutating func logTreatment(_ medicationID: ItemID, on day: CalendarDay) {
    guard item(medicationID, in: .medication) != nil,
      !treatments(on: day).contains(where: { $0.medicationID == medicationID })
    else { return }
    var treatment = Treatment(medicationID: medicationID, day: day)
    treatment.amount = lastAmount(of: medicationID)
    treatments.append(treatment)
  }

  public mutating func setAmount(_ amount: DoseAmount?, ofTreatment id: Treatment.ID) {
    guard let index = treatments.firstIndex(where: { $0.id == id }) else { return }
    treatments[index].amount = amount
  }

  public mutating func deleteTreatment(_ id: Treatment.ID) {
    treatments.removeAll { $0.id == id }
    forgetUnusedHiddenItems()
  }

  /// The items someone added themselves, with removed ones only if they are in `selected`.
  public func customItems(_ kind: ItemKind, including selected: Set<ItemID>) -> [Item] {
    sorted(self[kind].filter { !$0.isHidden || selected.contains($0.id) }.map(\.item))
  }

  public var listsOnlyChosenMedications: Bool {
    get { listedMedications?.onlyChosen ?? false }
    set {
      listedMedications = ListedMedications(onlyChosen: newValue, chosenIDs: chosenMedicationIDs)
    }
  }

  /// The built-in medications someone chose to list, kept while every medication is listed.
  public var chosenMedicationIDs: Set<ItemID> {
    get { listedMedications?.chosenIDs ?? [] }
    set {
      listedMedications = ListedMedications(
        onlyChosen: listsOnlyChosenMedications, chosenIDs: newValue)
    }
  }

  /// The group's built-in medications to list, always with those in `selected`. A search finds the
  /// ones that aren't listed too.
  public func medications(
    in group: CommonMedication.Group, including selected: Set<ItemID>, matching search: String
  ) -> [Item] {
    guard listsOnlyChosenMedications, Self.trimmed(search).isEmpty else {
      return group.items.matching(search)
    }
    let listed = chosenMedicationIDs.union(selected)
    return group.items.filter { listed.contains($0.id) }
  }

  public func items(_ ids: Set<ItemID>, in kind: ItemKind) -> [Item] {
    sorted(ids.compactMap { item($0, in: kind) })
  }

  /// Returns the existing item when one already has the name, so that its history isn't split.
  /// Returns nil for a blank name.
  public mutating func addItem(named name: String, to kind: ItemKind) -> ItemID? {
    let name = Self.trimmed(name)
    guard !name.isEmpty else { return nil }
    if let existing = itemID(named: name, in: kind) {
      if let index = self[kind].firstIndex(where: { $0.id == existing }) {
        self[kind][index].isHidden = false
      } else if kind == .medication, listsOnlyChosenMedications {
        chosenMedicationIDs.insert(existing)
      }
      return existing
    }
    let id = ItemID(rawValue: "custom-" + UUID().uuidString)
    self[kind].append(CustomItem(id: id, name: name))
    return id
  }

  /// Returns false, changing nothing, when the name is blank or another item has it.
  public mutating func renameItem(_ id: ItemID, to name: String, in kind: ItemKind) -> Bool {
    let name = Self.trimmed(name)
    guard !name.isEmpty, let index = self[kind].firstIndex(where: { $0.id == id }),
      [nil, id].contains(itemID(named: name, in: kind))
    else { return false }
    self[kind][index].name = name
    return true
  }

  /// Stops offering an item. Migraines that already have it keep it.
  public mutating func removeItem(_ id: ItemID, from kind: ItemKind) {
    guard let index = self[kind].firstIndex(where: { $0.id == id }) else { return }
    self[kind][index].isHidden = true
    forgetUnusedHiddenItems()
  }

  private mutating func forgetUnusedHiddenItems() {
    let used = Set(
      migraines.flatMap { Array($0.causeIDs) + $0.doses.map(\.medicationID) }
        + treatments.map(\.medicationID))
    customCauses.removeAll { $0.isHidden && !used.contains($0.id) }
    medications.removeAll { $0.isHidden && !used.contains($0.id) }
  }

  private subscript(kind: ItemKind) -> [CustomItem] {
    get {
      switch kind {
      case .cause: customCauses
      case .medication: medications
      }
    }
    set {
      switch kind {
      case .cause: customCauses = newValue
      case .medication: medications = newValue
      }
    }
  }

  private func everyItem(in kind: ItemKind) -> [Item] {
    kind.builtInItems + self[kind].map(\.item)
  }

  func item(_ id: ItemID, in kind: ItemKind) -> Item? {
    everyItem(in: kind).first { $0.id == id }
  }

  private func itemID(named name: String, in kind: ItemKind) -> ItemID? {
    everyItem(in: kind).first { Self.comparable($0.name) == Self.comparable(name) }?.id
  }

  private func sorted(_ items: [Item]) -> [Item] {
    items.sorted { Self.isOrdered($0, before: $1) }
  }

  /// By name, then by ID so that the order is always the same.
  static func isOrdered(_ first: Item, before second: Item) -> Bool {
    (comparable(first.name), first.id.rawValue) < (comparable(second.name), second.id.rawValue)
  }

  static func trimmed(_ name: String) -> String {
    name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
  }

  static func comparable(_ name: String) -> String {
    name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
  }
}

private struct ListedMedications: Codable, Equatable, Sendable {
  var onlyChosen: Bool
  var chosenIDs: Set<ItemID>
}
