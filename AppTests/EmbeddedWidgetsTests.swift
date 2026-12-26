import Foundation
import Testing

/// App Store Connect rejects an upload whose extension doesn't fit its app.
@Test func theAppEmbedsWidgetsThatMatchIt() throws {
  let app = Bundle.main
  let plugIns = try #require(app.builtInPlugInsURL)
  let widgets = try #require(
    Bundle(url: plugIns.appending(path: "MigraineTrackerWidgets.appex")))
  let appIdentifier = try #require(app.bundleIdentifier)
  #expect(widgets.bundleIdentifier == appIdentifier + ".widgets")
  for key in ["CFBundleShortVersionString", "CFBundleVersion", "CFBundleDisplayName"] {
    let value = try #require(app.object(forInfoDictionaryKey: key) as? String)
    #expect(widgets.object(forInfoDictionaryKey: key) as? String == value)
  }
}
