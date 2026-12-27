import MigraineTrackerCore
import SwiftUI

struct CalendarView: View {
  let log: MigraineLog
  let now: Date
  let timeZone: TimeZone
  @Binding var selectedDay: CalendarDay
  @Binding var form: LogForm?

  @Environment(MigraineStore.self) private var store
  @State private var saveFailed = false

  var body: some View {
    List {
      Section {
        MonthCalendar(
          migraineDays: log.days(now: now), treatmentDays: log.treatmentDays,
          today: CalendarDay(now, in: timeZone), timeZone: timeZone, selectedDay: $selectedDay)
      }
      Section(title(of: selectedDay)) {
        let migraines = log.migraines(on: selectedDay, now: now)
        ForEach(migraines) { migraine in
          Button {
            form = .migraine(migraine, isNew: false)
          } label: {
            MigraineRow(
              migraine: migraine, causes: log.items(migraine.causeIDs, in: .cause),
              medications: log.items(
                Set(migraine.doses.map(\.medicationID)), in: .medication))
          }
          .foregroundStyle(.primary)
        }
        let treatments = log.treatments(on: selectedDay)
        ForEach(treatments) { treatment in
          let name = log.items([treatment.medicationID], in: .medication).first?.name ?? ""
          Button {
            form = .treatment(treatment, name: name)
          } label: {
            LabeledContent {
              if let amount = treatment.amount { Text(amount.text) }
            } label: {
              Label(name, systemImage: "pills.fill")
            }
          }
          .foregroundStyle(.primary)
          .swipeActions {
            Button("Delete", role: .destructive) { delete(treatment) }
          }
        }
        if migraines.isEmpty, treatments.isEmpty {
          Text("Nothing logged.")
            .foregroundStyle(.secondary)
        }
      }
    }
    .navigationTitle("Migraines")
    .toolbarTitleDisplayMode(
      ProcessInfo.processInfo.arguments.contains("-before")
        ? .automatic
        : .inlineLarge
          .contentMargins(
            .top, ProcessInfo.processInfo.arguments.contains("-before") ? nil : 8,
            for: .scrollContent)
    )
    .saveFailureAlert(isPresented: $saveFailed)
  }

  private func title(of day: CalendarDay) -> String {
    day.date(atTimeOf: now, in: timeZone)
      .formatted(Date.FormatStyle(date: .complete, time: .omitted, timeZone: timeZone))
  }

  private func delete(_ treatment: Treatment) {
    do {
      try store.change { $0.deleteTreatment(treatment.id) }
    } catch {
      saveFailed = true
    }
  }
}
