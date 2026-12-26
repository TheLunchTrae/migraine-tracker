import MigraineTrackerCore
import SwiftUI

@main
struct MigraineTrackerApp: App {
  @State private var store = MigraineStore(file: .shared)

  var body: some Scene {
    WindowGroup {
      LogView()
        .environment(store)
    }
  }
}
