import Combine
import MigraineTrackerCore
import SwiftUI

struct MainView: View {
  @Environment(MigraineStore.self) private var store
  @Environment(\.scenePhase) private var scenePhase
  @State private var now = Date.now
  @State private var timeZone = TimeZone.current
  @State private var selectedDay = CalendarDay(.now, in: .current)
  @State private var tab = MainTab.calendar
  @State private var isChoosingWhatToAdd = false
  @State private var form: LogForm?
  @State private var isShowingSettings = false
  @State private var problem: SpokenEntry.Problem?
  @State private var saveFailed = false
  @ScaledMetric private var addChoiceIconWidth = 28.0

  private enum MainTab {
    case calendar
    case totals
    case add
  }

  var body: some View {
    Group {
      if let log = store.log {
        tabs(log)
      } else if let error = store.readError {
        unreadable(error)
      } else {
        ProgressView()
      }
    }
    .sheet(item: $form, onDismiss: askAboutNextProblem) { form in
      switch form {
      case .migraine(let migraine, let isNew): MigraineForm(migraine: migraine, isNew: isNew)
      case .newTreatment(let day): TreatmentPicker(day: day)
      case .treatment(let treatment, let name): TreatmentForm(treatment: treatment, name: name)
      }
    }
    .onChange(of: scenePhase, initial: true) {
      if scenePhase == .active { refresh() }
    }
    .onChange(of: store.problems, initial: true, askAboutNextProblem)
    .onChange(of: isChoosingWhatToAdd, askAboutNextProblem)
    .onChange(of: saveFailed, askAboutNextProblem)
    .siriProblemAlert($problem, saveFailed: $saveFailed)
    .saveFailureAlert(isPresented: $saveFailed)
    .onReceive(clockChanges) { _ in updateToday() }
  }

  private func tabs(_ log: MigraineLog) -> some View {
    TabView(selection: tabSelection) {
      Tab("Calendar", systemImage: "calendar", value: .calendar) {
        NavigationStack {
          CalendarView(
            log: log, now: now, timeZone: timeZone, selectedDay: $selectedDay, form: $form,
            isShowingSettings: $isShowingSettings)
        }
      }
      Tab("Totals", systemImage: "chart.bar.xaxis", value: .totals) {
        NavigationStack {
          TotalsView(now: now, timeZone: timeZone)
        }
      }
      Tab("Add", systemImage: "plus", value: .add, role: .prominent) {
        Color(.systemGroupedBackground).ignoresSafeArea()
      }
      .accessibilityHint("Choose a migraine or a treatment.")
      .popover(isPresented: $isChoosingWhatToAdd) {
        addChoices
          .presentationCompactAdaptation(.popover)
      }
    }
    .tabBarMinimizeBehavior(.onScrollDown)
  }

  /// The system has no button that sits beside the tabs, so Add is a tab that never stays selected.
  private var tabSelection: Binding<MainTab> {
    Binding {
      tab
    } set: { newTab in
      if newTab == .add {
        isChoosingWhatToAdd = true
      } else {
        tab = newTab
      }
    }
  }

  private var addChoices: some View {
    VStack(alignment: .leading, spacing: 0) {
      Button(action: addMigraine) {
        Label("Migraine", systemImage: "brain.head.profile")
          .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
          .contentShape(.rect)
      }
      Divider()
      Button(action: addTreatment) {
        Label("Treatment", systemImage: "pills.fill")
          .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
          .contentShape(.rect)
      }
    }
    .buttonStyle(.plain)
    .labelReservedIconWidth(addChoiceIconWidth)
    .padding(.horizontal)
    .padding(.vertical, 8)
    .frame(minWidth: 200)
    .fixedSize()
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

  private func addMigraine() {
    isChoosingWhatToAdd = false
    updateToday()
    form = .migraine(Migraine(on: dayToAddTo, now: now, timeZone: timeZone), isNew: true)
  }

  private func addTreatment() {
    isChoosingWhatToAdd = false
    updateToday()
    form = .newTreatment(dayToAddTo)
  }

  /// The day selected on the calendar counts only while the calendar is showing.
  private var dayToAddTo: CalendarDay {
    tab == .calendar && !isShowingSettings ? selectedDay : today
  }

  private func refresh() {
    updateToday()
    store.read()
    askAboutNextProblem()
  }

  /// Waits while something else is showing, because an alert can't appear over it from here.
  private func askAboutNextProblem() {
    guard form == nil, !isChoosingWhatToAdd, !saveFailed, problem == nil else { return }
    problem = store.problems.first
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

enum LogForm: Identifiable {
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
