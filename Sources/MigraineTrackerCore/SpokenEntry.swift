import Foundation

/// A cause or medication someone named to Siri.
public struct SpokenItem: Codable, Hashable, Sendable {
  /// Nil when the name hasn't been matched to an item, such as while the log can't be read.
  public var id: ItemID?
  /// Finds the item when it has no ID, or was removed since.
  public var name: String

  public init(id: ItemID? = nil, name: String) {
    self.id = id
    self.name = name
  }

  /// Shortcuts save this, so it has to keep its form. It carries the name because an item someone
  /// added can't be looked up while the phone is locked.
  public var identifier: String { "\(id?.rawValue ?? "")/\(name)" }

  public init?(identifier: String) {
    guard let slash = identifier.firstIndex(of: "/") else { return nil }
    let id = identifier[..<slash]
    self.init(
      id: id.isEmpty ? nil : ItemID(rawValue: String(id)),
      name: String(identifier[identifier.index(after: slash)...]))
  }
}

/// Something to log that may have to wait until the log can be read.
public struct SpokenEntry: Identifiable, Codable, Equatable, Sendable {
  public enum Kind: Codable, Equatable, Sendable {
    /// Started when it was logged without a start, and still going without an end.
    case migraine(start: Date? = nil, end: Date? = nil, painLevel: Int? = nil, causes: [SpokenItem])
    case endMigraine(at: Date)
    /// When no amount was said, the last one taken before `time` is used.
    case medication(SpokenItem, amount: SpokenAmount? = nil, time: Date)
  }

  /// What needs the person before an entry can be added.
  public struct Problem: Error, Identifiable, Equatable, Sendable {
    public enum Reason: Equatable, Sendable {
      case unknownName(SpokenItem, ItemKind)
      case severalMatches(SpokenItem, ItemKind, [Item])
      case noMigraineToEnd
    }

    public let entry: SpokenEntry
    public let reason: Reason

    public var id: SpokenEntry.ID { entry.id }

    /// The cause or medication to ask about.
    public var item: SpokenItem? {
      switch reason {
      case .unknownName(let item, _), .severalMatches(let item, _, _): item
      case .noMigraineToEnd: nil
      }
    }
  }

  /// Also the ID of the migraine, dose or treatment it becomes, so adding it twice is harmless.
  public let id: UUID
  public let loggedAt: Date
  /// Where it was logged.
  public let timeZoneIdentifier: String
  public private(set) var kind: Kind

  public init(id: UUID = UUID(), loggedAt: Date, timeZone: TimeZone, kind: Kind) {
    self.id = id
    self.loggedAt = loggedAt
    timeZoneIdentifier = timeZone.identifier
    self.kind = kind
  }

  public var timeZone: TimeZone { TimeZone(identifier: timeZoneIdentifier) ?? .gmt }

  /// When what it describes happened.
  public var time: Date {
    switch kind {
    case .migraine(let start, _, _, _): start ?? loggedAt
    case .endMigraine(let time): time
    case .medication(_, _, let time): time
    }
  }

  /// Replaces what was said with the item that was meant.
  public func replacing(_ item: SpokenItem, with id: ItemID) -> Self {
    var entry = self
    let replacement = SpokenItem(id: id, name: item.name)
    switch kind {
    case .migraine(let start, let end, let painLevel, let causes):
      entry.kind = .migraine(
        start: start, end: end, painLevel: painLevel,
        causes: causes.map { $0 == item ? replacement : $0 })
    case .medication(item, let amount, let time):
      entry.kind = .medication(replacement, amount: amount, time: time)
    case .medication, .endMigraine:
      break
    }
    return entry
  }

  /// A migraine without that cause, or nil for an entry with nothing left to log.
  public func leavingOut(_ item: SpokenItem) -> Self? {
    guard case .migraine(let start, let end, let painLevel, let causes) = kind else { return nil }
    var entry = self
    entry.kind = .migraine(
      start: start, end: end, painLevel: painLevel, causes: causes.filter { $0 != item })
    return entry
  }
}

/// What an entry became, as saved in the log.
public enum AddedEntry: Equatable, Sendable {
  case migraine(Migraine)
  case endedMigraine(Migraine)
  case dose(Dose, in: Migraine)
  case treatment(Treatment)
}

extension MigraineLog {
  /// Adds an entry, or changes nothing when it needs the person or was added before.
  @discardableResult
  public mutating func add(_ entry: SpokenEntry) throws(SpokenEntry.Problem) -> AddedEntry {
    switch entry.kind {
    case .migraine(_, let end, let painLevel, let causes):
      if let migraine = migraines.first(where: { $0.id == entry.id }) {
        return .migraine(migraine)
      }
      var migraine = Migraine(
        id: entry.id, start: entry.time, end: end, timeZone: entry.timeZone, painLevel: painLevel)
      for cause in causes {
        migraine.causeIDs.insert(try itemID(for: cause, in: .cause, entry: entry))
      }
      save(migraine)
      return .migraine(savedMigraine(migraine))

    case .endMigraine(let time):
      if let ended = migraines.last(where: { $0.endedByEntryID == entry.id }) {
        return .endedMigraine(ended)
      }
      guard var migraine = ongoingMigraine(at: time) else {
        throw SpokenEntry.Problem(entry: entry, reason: .noMigraineToEnd)
      }
      migraine.end = time
      migraine.endedByEntryID = entry.id
      save(migraine)
      return .endedMigraine(savedMigraine(migraine))

    case .medication(let medication, let amount, let time):
      return try addMedication(medication, amount: amount, time: time, entry: entry)
    }
  }

  /// Adds the waiting entries that don't need the person. Ones after a migraine that does stay
  /// waiting too, because whether they belong to it depends on the answer.
  public mutating func add(
    waiting entries: [SpokenEntry]
  ) -> (addedIDs: [SpokenEntry.ID], problems: [SpokenEntry.Problem]) {
    var addedIDs: [SpokenEntry.ID] = []
    var problems: [SpokenEntry.Problem] = []
    for entry in entries {
      do {
        try add(entry)
        addedIDs.append(entry.id)
      } catch {
        problems.append(error)
        if case .migraine = entry.kind { break }
      }
    }
    return (addedIDs, problems)
  }

  /// The migraine that ending one at this time would end: of those still going, the last to start.
  public func ongoingMigraine(at time: Date) -> Migraine? {
    migraines.filter { $0.end == nil && $0.start < time.wholeMinute }.max { $0.start < $1.start }
  }

  /// The items a spoken name could mean: those with exactly that name or brand name, or else those
  /// that differ only in spaces and punctuation, or else those that start with it, such as "Nurtec"
  /// for Nurtec ODT.
  public func items(named name: String, in kind: ItemKind) -> [Item] {
    let name = Self.comparable(Self.trimmed(name))
    guard !name.isEmpty else { return [] }
    let namesByItem = offeredItems(kind).map { item in
      (item: item, names: ([item.name] + item.brandNames).map(Self.comparable))
    }
    let exact = namesByItem.filter { $0.names.contains(name) }
    guard exact.isEmpty else { return exact.map(\.item) }
    func plain(_ name: String) -> String { name.filter { $0.isLetter || $0.isNumber } }
    let plainName = plain(name)
    let similar = namesByItem.filter { $0.names.contains { plain($0) == plainName } }
    guard similar.isEmpty || plainName.isEmpty else { return similar.map(\.item) }
    return namesByItem.filter { candidate in
      candidate.names.contains {
        guard $0.hasPrefix(name), let next = $0.dropFirst(name.count).first else { return false }
        return !next.isLetter && !next.isNumber
      }
    }.map(\.item)
  }

  /// The items with a name or brand name that starts with this text.
  public func items(startingWith text: String, in kind: ItemKind) -> [Item] {
    let text = Self.comparable(Self.trimmed(text))
    return offeredItems(kind).filter { item in
      ([item.name] + item.brandNames).contains { Self.comparable($0).hasPrefix(text) }
    }
  }

  /// Every item that can be chosen: the person's own, then the built-in ones.
  public func offeredItems(_ kind: ItemKind) -> [Item] {
    customItems(kind, including: []) + kind.builtInItems
  }

  private mutating func addMedication(
    _ medication: SpokenItem, amount: SpokenAmount?, time: Date, entry: SpokenEntry
  ) throws(SpokenEntry.Problem) -> AddedEntry {
    for migraine in migraines {
      if let dose = migraine.doses.first(where: { $0.id == entry.id }) {
        return .dose(dose, in: migraine)
      }
    }
    if let treatment = treatments.first(where: { $0.id == entry.id }) {
      return .treatment(treatment)
    }
    let medicationID = try itemID(for: medication, in: .medication, entry: entry)
    let lastAmount = lastAmount(of: medicationID, before: (time, entry.timeZone))
    // An amount that was said but isn't clear stays empty instead of becoming the last one.
    let amount =
      amount.map { $0.doseAmount(of: medicationID, lastAmount: lastAmount) } ?? lastAmount
    let isOnlyPreventive =
      CommonMedication(rawValue: medicationID.rawValue)?.groups == [.preventive]
    if !isOnlyPreventive, var migraine = migraine(covering: time) {
      let dose = Dose(
        id: entry.id, medicationID: medicationID, time: time.wholeMinute, amount: amount)
      migraine.doses.append(dose)
      save(migraine)
      return .dose(dose, in: savedMigraine(migraine))
    }
    let treatment = Treatment(
      id: entry.id, medicationID: medicationID, day: CalendarDay(time, in: entry.timeZone),
      amount: amount)
    treatments.append(treatment)
    return .treatment(treatment)
  }

  private func migraine(covering time: Date) -> Migraine? {
    let time = time.wholeMinute
    return migraines.filter { $0.start <= time && $0.end ?? .distantFuture >= time }
      .max { $0.start < $1.start }
  }

  private func savedMigraine(_ migraine: Migraine) -> Migraine {
    migraines.first { $0.id == migraine.id } ?? migraine
  }

  private func itemID(
    for spoken: SpokenItem, in kind: ItemKind, entry: SpokenEntry
  ) throws(SpokenEntry.Problem) -> ItemID {
    if let id = spoken.id, offeredItems(kind).contains(where: { $0.id == id }) { return id }
    let matches = items(named: spoken.name, in: kind)
    if matches.count == 1 { return matches[0].id }
    throw SpokenEntry.Problem(
      entry: entry,
      reason: matches.isEmpty
        ? .unknownName(spoken, kind) : .severalMatches(spoken, kind, matches))
  }
}
