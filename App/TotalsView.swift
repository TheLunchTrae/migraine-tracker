import MigraineTrackerCore
import SwiftUI

struct TotalsView: View {
  let now: Date
  let timeZone: TimeZone
  let addMigraine: () -> Void
  let addTreatment: () -> Void

  @Environment(MigraineStore.self) private var store
  @State private var choice = PeriodChoice.pastMonth
  @State private var customDates = CustomDates()

  private enum PeriodChoice: CaseIterable {
    case pastWeek
    case pastMonth
    case pastYear
    case allTime
    case custom

    var title: String {
      switch self {
      case .pastWeek: "Past Week"
      case .pastMonth: "Past Month"
      case .pastYear: "Past Year"
      case .allTime: "All Time"
      case .custom: "Custom"
      }
    }
  }

  var body: some View {
    Group {
      if let log = store.log, !log.migraines.isEmpty || !log.treatments.isEmpty {
        list(log.totals(for: period, now: now, timeZone: timeZone))
      } else {
        ContentUnavailableView {
          Label("Nothing to Add Up Yet", systemImage: "chart.bar.xaxis")
        } description: {
          Text("Your totals and trends appear here once you add a migraine or treatment.")
        } actions: {
          Menu("Log", systemImage: "plus") {
            Button("Migraine", systemImage: "brain.head.profile", action: addMigraine)
            Button("Treatment", systemImage: "pills.fill", action: addTreatment)
          }
          .accessibilityHint("Choose a migraine or a treatment.")
          .menuOrder(.fixed)
          .buttonStyle(.borderedProminent)
          .controlSize(.large)
        }
      }
    }
    .navigationTitle("Stats")
    .toolbarTitleDisplayMode(
      ProcessInfo.processInfo.arguments.contains("-before") ? .automatic : .inlineLarge
    )
    .contentMargins(
      .top, ProcessInfo.processInfo.arguments.contains("-before") ? nil : 8, for: .scrollContent)
  }

  private func list(_ totals: Totals) -> some View {
    List {
      periodPicker
      if let days = totals.days {
        MigraineTotals(totals: totals, days: days, timeZone: timeZone)
        CountSection(title: "Causes", counts: causeCounts(totals))
        CountSection(title: "Medications Taken", counts: medicationCounts(totals))
        CountSection(title: "Types of Medication", counts: typeCounts(totals))
        relief(totals)
      } else {
        Section {
          Text("You hadn’t logged anything by then.")
            .foregroundStyle(.secondary)
        }
      }
    }
  }

  private var periodPicker: some View {
    Section {
      Picker("Period", selection: $choice) {
        ForEach(PeriodChoice.allCases, id: \.self) { Text($0.title).tag($0) }
      }
      if choice == .custom {
        DatePicker(
          "From", selection: customStart, in: ...customDates.end(now: now),
          displayedComponents: .date)
        DatePicker(
          "To", selection: customEnd, in: customDates.start(now: now)...latestCustomEnd,
          displayedComponents: .date)
      }
    }
    .environment(\.timeZone, timeZone)
  }

  private var customStart: Binding<Date> {
    Binding {
      customDates.start(now: now)
    } set: {
      customDates.chooseStart($0)
    }
  }

  private var customEnd: Binding<Date> {
    Binding {
      customDates.end(now: now)
    } set: {
      customDates.chooseEnd($0, now: now)
    }
  }

  private var latestCustomEnd: Date {
    max(customDates.start(now: now), customDates.end(now: now), now)
  }

  @ViewBuilder
  private func relief(_ totals: Totals) -> some View {
    if !totals.medications.isEmpty {
      Section {
        if totals.relief.isEmpty {
          Text("No answers in this period.")
            .foregroundStyle(.secondary)
        } else {
          ReliefRows(relief: totals.relief)
          NavigationLink("Changes Over Time") {
            ReliefView(
              title: "All Medications", relief: totals.relief, trend: totals.reliefTrend,
              interval: totals.trendInterval, timeZone: timeZone)
          }
        }
      } header: {
        Text("Relief")
      } footer: {
        Text(
          "From what you entered for each dose. Pain and time to relief only count doses that helped."
        )
      }
    }
    let answered = totals.medications.filter { !$0.relief.isEmpty }
    if !answered.isEmpty {
      Section("Relief by Medication") {
        ForEach(answered) { medication in
          NavigationLink {
            ReliefView(
              title: medication.item.name, relief: medication.relief,
              trend: medication.reliefTrend, interval: totals.trendInterval, timeZone: timeZone)
          } label: {
            VStack(alignment: .leading) {
              Text(medication.item.name)
              if let helped = medication.relief.helped {
                Text(helped.summary)
                  .font(.subheadline)
                  .foregroundStyle(.secondary)
              }
            }
          }
        }
      }
    }
  }

  private var period: TotalsPeriod {
    switch choice {
    case .pastWeek: .pastWeek
    case .pastMonth: .pastMonth
    case .pastYear: .pastYear
    case .allTime: .allTime
    case .custom:
      .custom(
        CalendarDay(customDates.start(now: now), in: timeZone),
        CalendarDay(customDates.end(now: now), in: timeZone))
    }
  }

  private func causeCounts(_ totals: Totals) -> [NamedCount] {
    totals.causes.map {
      NamedCount(id: $0.id, name: $0.item.name, count: countText($0.migraineCount, "migraine"))
    }
  }

  private func medicationCounts(_ totals: Totals) -> [NamedCount] {
    totals.medications.map {
      NamedCount(id: $0.id, name: $0.item.name, count: countText($0.timesTaken, "time"))
    }
  }

  private func typeCounts(_ totals: Totals) -> [NamedCount] {
    totals.medicationTypes.map {
      NamedCount(id: $0.id, name: $0.type.title, count: countText($0.timesTaken, "time"))
    }
  }
}

private struct MigraineTotals: View {
  let totals: Totals
  let days: ClosedRange<CalendarDay>
  let timeZone: TimeZone

  var body: some View {
    Section {
      LabeledContent("Migraines", value: totals.migraineCount, format: .number)
      ForEach(Totals.AverageUnit.allCases, id: \.self) { unit in
        if let average = totals.averageMigraines(per: unit) {
          LabeledContent(unit.title, value: averageText(average))
        }
      }
    } footer: {
      Text(footer)
    }
    if totals.migraineTrend.count > 1 {
      Section("Migraines per \(totals.trendInterval.name)") {
        MigraineChart(points: totals.migraineTrend, days: days, timeZone: timeZone)
      }
    }
  }

  private var footer: String {
    let counted = "\(days.text(in: timeZone)), including days without a migraine."
    let missing = Totals.AverageUnit.allCases.first { totals.averageMigraines(per: $0) == nil }
    guard let missing else { return counted }
    guard missing != .day else {
      return "\(counted) Averages need at least \(missing.minimumDayCount) days."
    }
    return "\(counted) \(missing.title) needs at least \(missing.minimumDayCount) days."
  }
}

private struct NamedCount: Identifiable {
  let id: AnyHashable
  let name: String
  let count: String
}

private struct CountSection: View {
  let title: String
  let counts: [NamedCount]

  private static let shortCount = 5

  var body: some View {
    Section(title) {
      if counts.isEmpty {
        Text("None in this period.")
          .foregroundStyle(.secondary)
      }
      rows(counts.prefix(Self.shortCount))
      if counts.count > Self.shortCount {
        NavigationLink("Show All") {
          List { rows(counts[...]) }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
        }
      }
    }
  }

  private func rows(_ counts: ArraySlice<NamedCount>) -> some View {
    ForEach(counts) { count in
      LabeledContent(count.name, value: count.count)
    }
  }
}

extension Totals.MedicationType {
  fileprivate var title: String {
    switch self {
    case .common(let group): group.title
    case .custom: "Your Medications"
    }
  }
}
