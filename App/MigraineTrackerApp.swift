import MigraineTrackerCore
import Foundation
import SwiftUI
import WidgetKit

@main
struct MigraineTrackerApp: App {
  @State private var store = Self.makeStore()

  static func makeStore() -> MigraineStore {
    guard ProcessInfo.processInfo.arguments.contains("-probe") else {
      return MigraineStore(
        file: .shared, reloadWidgets: { WidgetCenter.shared.reloadAllTimelines() })
    }
    let store = MigraineStore(
      file: MigraineLogFile(
        url: FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json")))
    store.read()
    guard !ProcessInfo.processInfo.arguments.contains("-empty") else { return store }
    try? store.change { log in
      log.listsOnlyChosenMedications = true
      log.chosenMedicationIDs = [CommonMedication.sumatriptan.id]
      for (daysAgo, pain) in [(0, 7), (2, 5), (8, 8), (15, 4), (23, 6)] {
        let start = Date.now.addingTimeInterval(-86400 * Double(daysAgo) - 7200)
        log.save(
          Migraine(
            start: start, end: start.addingTimeInterval(5400), timeZone: .current, painLevel: pain,
            causeIDs: [CommonCause.poorSleep.id]))
      }
      log.logTreatment(CommonMedication.eptinezumab.id, on: CalendarDay(.now, in: .current))
    }
    return store
  }

  var body: some Scene {
    WindowGroup {
      MainView()
        .environment(store)
    }
  }
}
