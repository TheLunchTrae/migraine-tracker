import Foundation

/// What was logged over a period. `MigraineLog.totals` makes it.
public struct Totals: Equatable, Sendable {
  public enum AverageUnit: CaseIterable, Sendable {
    case day
    case week
    case month
    case year

    var dayCount: Double {
      switch self {
      case .day: 1
      case .week: 7
      case .month: 365.2425 / 12
      case .year: 365.2425
      }
    }

    /// A few days say little about a month or a year, so an average needs about as many days as it
    /// describes. An average per day needs a week, because tracking often starts with a migraine.
    public var minimumDayCount: Int {
      switch self {
      case .day, .week: 7
      case .month: 28
      case .year: 365
      }
    }
  }

  public struct Cause: Identifiable, Equatable, Sendable {
    public let item: Item
    public let migraineCount: Int

    public var id: ItemID { item.id }
  }

  public struct Medication: Identifiable, Equatable, Sendable {
    public let item: Item
    /// Doses for migraines and day treatments together.
    public let timesTaken: Int
    public let relief: Relief
    public let reliefTrend: [ReliefPoint]

    public var id: ItemID { item.id }
  }

  public enum MedicationType: Hashable, Sendable {
    case common(CommonMedication.Group)
    /// The medications someone added themselves.
    case custom

    fileprivate static let all = CommonMedication.Group.allCases.map(Self.common) + [.custom]

    fileprivate init(_ use: MedicationUse) {
      guard let groups = CommonMedication(rawValue: use.medicationID.rawValue)?.groups else {
        self = .custom
        return
      }
      let isTreatment = use.dose == nil
      let group =
        CommonMedication.Group.allCases.first {
          groups.contains($0) && ($0 == .preventive) == isTreatment
        } ?? CommonMedication.Group.allCases.first(where: groups.contains)
      self = group.map(Self.common) ?? .custom
    }
  }

  public struct MedicationTypeTotal: Identifiable, Equatable, Sendable {
    public let type: MedicationType
    public let timesTaken: Int

    public var id: MedicationType { type }
  }

  public struct MigrainePoint: Identifiable, Equatable, Sendable {
    public let days: ClosedRange<CalendarDay>
    public let migraineCount: Int

    public var id: CalendarDay { days.lowerBound }
  }

  public struct ReliefPoint: Identifiable, Equatable, Sendable {
    public let days: ClosedRange<CalendarDay>
    /// Has nil for whatever wasn't answered in these days.
    public let relief: Relief

    public var id: CalendarDay { days.lowerBound }
  }

  /// From the later of the period's start and the first day anything was logged. Nil when nothing
  /// had been logged by the period's end.
  public let days: ClosedRange<CalendarDay>?
  /// Includes days without a migraine.
  public let dayCount: Int
  /// Each migraine counts once, on the day it started.
  public let migraineCount: Int
  /// Most common first, then by name.
  public let causes: [Cause]
  /// Most taken first, then by name.
  public let medications: [Medication]
  /// Most taken first.
  public let medicationTypes: [MedicationTypeTotal]
  public let relief: Relief
  public let trendInterval: TrendInterval
  /// Has a point for every part of the period, with a count of 0 where there were no migraines.
  public let migraineTrend: [MigrainePoint]
  /// Has a point for every part of the period.
  public let reliefTrend: [ReliefPoint]

  /// Nil when the days are too few for `minimumDayCount`.
  public func averageMigraines(per unit: AverageUnit) -> Double? {
    guard dayCount >= unit.minimumDayCount else { return nil }
    return Double(migraineCount) / Double(dayCount) * unit.dayCount
  }

  /// The one average to show where there's room for one: over the longest unit that fits in the days
  /// at least twice, since an average over the whole period only repeats the count. Nil when there
  /// are too few days for any average.
  public var mainAverageUnit: AverageUnit? {
    AverageUnit.allCases.last {
      averageMigraines(per: $0) != nil && Double(dayCount) >= 2 * $0.dayCount
    }
  }
}

extension MigraineLog {
  /// Migraines count on their start day, and doses on the day they were taken, in the time zone the
  /// migraine was logged in.
  public func totals(for period: TotalsPeriod, now: Date, timeZone: TimeZone) -> Totals {
    let startDays = migraines.map { CalendarDay($0.start, in: $0.timeZone) }
    let uses = medicationUses
    let loggedDays = Set(startDays + uses.map(\.day))
    let bounds = period.bounds(
      today: latestDay(in: loggedDays, today: CalendarDay(now, in: timeZone)))

    let first = loggedDays.min().map { max($0, bounds.first ?? $0) }
    let days = first.flatMap { $0 <= bounds.last ? $0...bounds.last : nil }
    let dayCount = days.map { $0.lowerBound.daysUntil($0.upperBound) + 1 } ?? 0
    let interval = TrendInterval(dayCount: dayCount)
    let ranges = days.map(interval.ranges) ?? []

    let countedMigraines = zip(migraines, startDays).filter { days?.contains($0.1) == true }
    let countedUses = uses.filter { days?.contains($0.day) == true }

    return Totals(
      days: days, dayCount: dayCount, migraineCount: countedMigraines.count,
      causes: causeTotals(countedMigraines.map(\.0)),
      medications: medicationTotals(countedUses, ranges: ranges),
      medicationTypes: medicationTypeTotals(countedUses),
      relief: Relief(countedUses.compactMap(\.dose)),
      trendInterval: interval,
      migraineTrend: ranges.map { range in
        Totals.MigrainePoint(
          days: range, migraineCount: countedMigraines.count { range.contains($0.1) })
      },
      reliefTrend: reliefTrend(countedUses, ranges: ranges))
  }

  private var medicationUses: [MedicationUse] {
    migraines.flatMap { migraine in
      migraine.doses.map {
        MedicationUse(
          medicationID: $0.medicationID, day: CalendarDay($0.time, in: migraine.timeZone), dose: $0)
      }
    }
      + treatments.map { MedicationUse(medicationID: $0.medicationID, day: $0.day, dose: nil) }
  }

  /// Something logged in a time zone further ahead can already be on tomorrow's date.
  private func latestDay(in loggedDays: Set<CalendarDay>, today: CalendarDay) -> CalendarDay {
    let tomorrow = today.adding(1, .day)
    return loggedDays.contains(tomorrow) ? tomorrow : today
  }

  private func causeTotals(_ migraines: [Migraine]) -> [Totals.Cause] {
    Dictionary(grouping: migraines.flatMap(\.causeIDs), by: \.self)
      .compactMap { id, uses in
        item(id, in: .cause).map { Totals.Cause(item: $0, migraineCount: uses.count) }
      }
      .sorted {
        $0.migraineCount == $1.migraineCount
          ? Self.isOrdered($0.item, before: $1.item) : $0.migraineCount > $1.migraineCount
      }
  }

  private func medicationTotals(
    _ uses: [MedicationUse], ranges: [ClosedRange<CalendarDay>]
  ) -> [Totals.Medication] {
    Dictionary(grouping: uses, by: \.medicationID)
      .compactMap { id, uses in
        item(id, in: .medication).map {
          Totals.Medication(
            item: $0, timesTaken: uses.count, relief: Relief(uses.compactMap(\.dose)),
            reliefTrend: reliefTrend(uses, ranges: ranges))
        }
      }
      .sorted {
        $0.timesTaken == $1.timesTaken
          ? Self.isOrdered($0.item, before: $1.item) : $0.timesTaken > $1.timesTaken
      }
  }

  /// Types taken equally often keep the order of `MedicationType.all`.
  private func medicationTypeTotals(_ uses: [MedicationUse]) -> [Totals.MedicationTypeTotal] {
    let usesByType = Dictionary(grouping: uses, by: Totals.MedicationType.init)
    return Totals.MedicationType.all.enumerated()
      .compactMap { position, type in
        usesByType[type].map {
          (position, Totals.MedicationTypeTotal(type: type, timesTaken: $0.count))
        }
      }
      .sorted { ($1.1.timesTaken, $0.0) < ($0.1.timesTaken, $1.0) }
      .map(\.1)
  }

  private func reliefTrend(
    _ uses: [MedicationUse], ranges: [ClosedRange<CalendarDay>]
  ) -> [Totals.ReliefPoint] {
    ranges.map { range in
      Totals.ReliefPoint(
        days: range,
        relief: Relief(uses.filter { range.contains($0.day) }.compactMap(\.dose)))
    }
  }
}

private struct MedicationUse {
  let medicationID: ItemID
  let day: CalendarDay
  /// Nil for a day treatment.
  let dose: Dose?
}
