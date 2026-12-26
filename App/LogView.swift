import MigraineTrackerCore
import SwiftUI

struct LogView: View {
  var testBuild = TestBuildIdentity(infoDictionary: Bundle.main.infoDictionary ?? [:])

  @Environment(MigraineStore.self) private var store
  @Environment(\.scenePhase) private var scenePhase
  @State private var now = Date.now
  @State private var selectedDay = CalendarDay(.now, in: .current)
  @State private var editedMigraine: Migraine?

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
    }
    .sheet(item: $editedMigraine) { MigraineForm(migraine: $0) }
    .onChange(of: scenePhase, initial: true) {
      if scenePhase == .active { refresh() }
    }
  }

  private func list(_ log: MigraineLog) -> some View {
    List {
      Section {
        MonthCalendar(
          markedDays: log.days(now: now), today: CalendarDay(now, in: .current),
          selectedDay: $selectedDay)
      }
      Section(title(of: selectedDay)) {
        let migraines = log.migraines(on: selectedDay, now: now)
        ForEach(migraines) { migraine in
          Button {
            editedMigraine = migraine
          } label: {
            MigraineRow(migraine: migraine, causes: log.causes(migraine.causeIDs))
          }
          .foregroundStyle(.primary)
        }
        if migraines.isEmpty {
          Text("No migraines logged.")
            .foregroundStyle(.secondary)
        }
        Button("Add Migraine", action: addMigraine)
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
    day.date(atTimeOf: now, in: .current).formatted(date: .complete, time: .omitted)
  }

  private func addMigraine() {
    now = .now
    editedMigraine = Migraine(on: selectedDay, now: now, timeZone: .current)
  }

  private func refresh() {
    let wasOnToday = selectedDay == CalendarDay(now, in: .current)
    now = .now
    let today = CalendarDay(now, in: .current)
    selectedDay = wasOnToday ? today : min(selectedDay, today)
    store.read()
  }
}
