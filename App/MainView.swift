import Combine
import MigraineTrackerCore
import SwiftUI
import UIKit

struct MainView: View {
  @Environment(MigraineStore.self) private var store
  @Environment(\.scenePhase) private var scenePhase
  @State private var now = Date.now
  @State private var timeZone = TimeZone.current
  @State private var selectedDay = CalendarDay(.now, in: .current)
  @State private var tab = MainTab.calendar
  @State private var isChoosingWhatToAdd = false
  @State private var form: LogForm?
  @State private var isShowingChosen = false
  @State private var isShowingPushed = false
  @ScaledMetric private var addChoiceIconWidth = 28.0

  private enum MainTab {
    case calendar
    case totals
    case settings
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
    .sheet(item: $form) { form in
      Group {
        switch form {
        case .migraine(let migraine, let isNew): MigraineForm(migraine: migraine, isNew: isNew)
        case .newTreatment(let day): TreatmentPicker(day: day)
        case .treatment(let treatment, let name): TreatmentForm(treatment: treatment, name: name)
        }
      }
      // A form that opens as the add choices close can miss the store on a Mac, which crashes it.
      .environment(store)
    }
    .onChange(of: scenePhase, initial: true) {
      if scenePhase == .active { refresh() }
    }
    .onReceive(clockChanges) { _ in updateToday() }
    .sheet(isPresented: $isShowingPushed) {
      NavigationStack(path: .constant([1])) {
        Text("Medication").navigationTitle("Medication")
          .navigationBarTitleDisplayMode(.inline)
          .navigationDestination(for: Int.self) { _ in SettingsView() }
      }
      .environment(store)
    }
    .task { await probe() }
  }

  private func probe() async {
    let arguments = ProcessInfo.processInfo.arguments
    guard arguments.contains("-probe") else { return }
    if arguments.contains("-stats") { tab = .totals }
    if arguments.contains("-settings") { tab = .settings }
    if arguments.contains("-chosen") {
      tab = .settings
      try? await Task.sleep(for: .seconds(1))
      isShowingChosen = true
    }
    if arguments.contains("-pushed") { isShowingPushed = true }
    try? await Task.sleep(for: .seconds(2))
    let moves: [CGFloat] =
      arguments.contains("-scrolled") ? [300] : arguments.contains("-back") ? [300, 0] : []
    for distance in moves {
      let window = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        .flatMap(\.windows).first { $0.isKeyWindow }
      if let scroll = window.flatMap(Self.visibleList) {
        scroll.setContentOffset(
          CGPoint(x: 0, y: distance - scroll.adjustedContentInset.top), animated: true)
      }
      try? await Task.sleep(for: .seconds(1))
    }
    try? await Task.sleep(for: .seconds(1))
    Self.savePicture()
  }

  private static func savePicture() {
    guard
      let window = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
        .flatMap(\.windows).first(where: \.isKeyWindow)
    else { return }
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1.5
    let picture = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
      window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
    }
    try? picture.jpegData(compressionQuality: 0.75)?
      .write(to: URL.documentsDirectory.appending(path: "picture.jpg"))
  }

  private static func visibleList(_ view: UIView) -> UIScrollView? {
    if let list = view as? UICollectionView, list.bounds.height > 300, !list.isHidden,
      list.window != nil
    {
      return list
    }
    for subview in view.subviews.reversed() where !subview.isHidden && subview.alpha > 0 {
      if let list = visibleList(subview) { return list }
    }
    return nil
  }

  private func tabs(_ log: MigraineLog) -> some View {
    TabView(selection: tabSelection) {
      Tab("Log", systemImage: "calendar", value: .calendar) {
        NavigationStack {
          CalendarView(
            log: log, now: now, timeZone: timeZone, selectedDay: $selectedDay, form: $form)
        }
      }
      Tab("Stats", systemImage: "chart.bar.xaxis", value: .totals) {
        NavigationStack {
          TotalsView(
            now: now, timeZone: timeZone, addMigraine: addMigraine, addTreatment: addTreatment)
        }
      }
      Tab("Settings", systemImage: "gearshape", value: .settings) {
        NavigationStack {
          SettingsView()
            .toolbarTitleDisplayMode(.inlineLarge)
            .navigationDestination(isPresented: $isShowingChosen) { MedicationChecklist() }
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
  private var dayToAddTo: CalendarDay { tab == .calendar ? selectedDay : today }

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
