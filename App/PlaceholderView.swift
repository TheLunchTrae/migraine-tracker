import MigraineTrackerCore
import SwiftUI

struct PlaceholderView: View {
  var testBuild = TestBuildIdentity(infoDictionary: Bundle.main.infoDictionary ?? [:])

  var body: some View {
    List {
      Section {
        Text("There’s nothing to track yet.")
      } header: {
        Text(Bundle.main.displayName)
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
}
