import SwiftUI
import WidgetKit

@main
struct MigraineTrackerWidgetBundle: WidgetBundle {
  var body: some Widget {
    MigrainesWidget()
    CausesWidget()
    MedicationsWidget()
  }
}
