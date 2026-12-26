import AppIntents
import MigraineTrackerCore
import SwiftUI
import WidgetKit

@main
struct MigraineTrackerApp: App {
  /// The only one, because it holds the log in memory and a second would save over its changes.
  private static let store = MigraineStore(
    file: .shared, reloadWidgets: { WidgetCenter.shared.reloadAllTimelines() })

  init() {
    let store = Self.store
    AppDependencyManager.shared.add(dependency: store)
    SiriShortcuts.updateAppShortcutParameters()
  }

  var body: some Scene {
    WindowGroup {
      MainView()
        .environment(Self.store)
    }
  }
}
