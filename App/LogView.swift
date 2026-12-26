import Combine
import MigraineTrackerCore
import SwiftUI

struct LogView: View {
  var testBuild = TestBuildIdentity(infoDictionary: Bundle.main.infoDictionary ?? [:])

  @Environment(MigraineStore.self) private var store
  @Environment(\.scenePhase) private var scenePhase
  @State private var now = Date.now
  @State private var timeZone = TimeZone.current
  @State private var selectedDay = CalendarDay(.now, in: .current)
  @State private var form: PresentedForm?
  @State private var saveFailed = false

  private enum PresentedForm: Identifiable {
    case migraine(Migraine, isNew: Bool)
    case newTreatment(CalendarDay)
    case treatment(Treatment, name: String)

    var id: AnyHashable {
      switch self {
      case .migraine(let migraine, _): migraine.id
      case .newTreatment(let day): day
      case .treatment(let treatment, _): treatment.id
      }
    }
  }

  var body: some View {
    NavigationStack {
      Group {
        if let log = store.log {
          list(log)
        } else if let error = store.readError {
          unreadable(error)
        } else {
          ProgressView()
        }
      }
      .navigationTitle("Migraines")
      .toolbar {
        if store.log != nil {
          Button("Add Migraine", systemImage: "plus", action: addMigraine)
        }
      }
      .toolbar {
        if store.log != nil {
          ToolbarItem(placement: .topBarLeading) {
            NavigationLink {
              SettingsView()
            } label: {
              Label("Settings", systemImage: "gearshape")
            }
          }
        }
      }
    }
    .sheet(item: $form) { form in
      switch form {
      case .migraine(let migraine, let isNew): MigraineForm(migraine: migraine, isNew: isNew)
      case .newTreatment(let day): TreatmentPicker(day: day)
      case .treatment(let treatment, let name): TreatmentForm(treatment: treatment, name: name)
      }
    }
    .saveFailureAlert(isPresented: $saveFailed)
    .onChange(of: scenePhase, initial: true) {
      if scenePhase == .active { refresh() }
    }
    .onReceive(clockChanges) { _ in updateToday() }
  }

  private func list(_ log: MigraineLog) -> some View {
    List {
      Section {
        MonthCalendar(
          migraineDays: log.days(now: now), treatmentDays: log.treatmentDays, today: today,
          timeZone: timeZone, selectedDay: $selectedDay)
      }
      Section {
        NavigationLink {
          TotalsView(now: now, timeZone: timeZone)
        } label: {
          Label("Totals and Trends", systemImage: "chart.bar.xaxis")
        }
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
        Button("Add Migraine", action: addMigraine)
        Button("Add Treatment", action: addTreatment)
      }
      if let testBuild {
        Section("Test Build") {
          LabeledContent("Version", value: testBuild.versionAndBuild)
          Link(destination: testBuild.commitURL) {
            LabeledContent("Commit", value: testBuild.shortCommit)
          }
        }
      }
    }
  }

  private func unreadable(_ error: any Error) -> some View {
    ContentUnavailableView {
      Label("Can’t Open Your Log", systemImage: "exclamationmark.triangle")
    } description: {
      if error as? MigraineLogFile.Failure == .savedByNewerVersion {
        Text("It was saved by a newer version of the app. Update the app to open it.")
      } else {
        Text("Your saved migraines couldn’t be read. They haven’t been changed.")
      }
    } actions: {
      Button("Try Again", action: refresh)
    }
  }

  private func title(of day: CalendarDay) -> String {
    day.date(atTimeOf: now, in: timeZone)
      .formatted(Date.FormatStyle(date: .complete, time: .omitted, timeZone: timeZone))
  }

  private func addMigraine() {
    updateToday()
    form = .migraine(Migraine(on: selectedDay, now: now, timeZone: timeZone), isNew: true)
  }

  private func addTreatment() {
    updateToday()
    form = .newTreatment(selectedDay)
  }

  private func delete(_ treatment: Treatment) {
    do {
      try store.change { $0.deleteTreatment(treatment.id) }
    } catch {
      saveFailed = true
    }
  }

  private func refresh() {
    updateToday()
    store.read()
  }

  private var today: CalendarDay { CalendarDay(now, in: timeZone) }

  private var clockChanges: some Publisher<Notification, Never> {
    NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
      .merge(with: NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange))
      .receive(on: DispatchQueue.main)
  }

  /// Follows today when it was selected, and never leaves a future day selected.
  private func updateToday() {
    let wasOnToday = selectedDay == today
    now = .now
    timeZone = .current
    selectedDay = wasOnToday ? today : min(selectedDay, today)
  }
}
