import MigraineTrackerCore
import SwiftUI
import WidgetKit

@main
struct MigraineTrackerApp: App {
  @State private var store = MigraineStore(
    file: .shared, reloadWidgets: { WidgetCenter.shared.reloadAllTimelines() })

  var body: some Scene {
    WindowGroup {
      MainView()
        .environment(store)
    }
  }
}
