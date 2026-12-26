import MigraineTrackerCore
import SwiftUI
import Testing
import UIKit

@testable import MigraineTracker

@MainActor
struct ScreenTests {
  @Test func theCalendarMarksDaysWithMigrainesAndFitsTheList() async throws {
    let store = try storeWithSamples()
    let window = try await show(LogView().environment(store))
    let calendar = try #require(window.firstDescendant(UICalendarView.self))
    #expect(calendar.bounds.height > 250)

    let day = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: .now)
    #expect(calendar.delegate?.calendarView?(calendar, decorationFor: day) != nil)
    let distantDay = DateComponents(year: 2001, month: 1, day: 1)
    #expect(calendar.delegate?.calendarView?(calendar, decorationFor: distantDay) == nil)
    capture(window, "log")
  }

  @Test func temporaryCaptures() async throws {
    let store = try storeWithSamples()
    let migraine = try #require(store.log?.migraines.first)
    capture(try await show(MigraineForm(migraine: migraine).environment(store)), "edit")
    capture(
      try await show(
        NavigationStack { CausePicker(selection: .constant(migraine.causeIDs)) }
          .environment(store)), "causes")
  }

  private func storeWithSamples() throws -> MigraineStore {
    let store = MigraineStore(
      file: MigraineLogFile(
        url: FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json")))
    store.read()
    try store.change { log in
      let wine = log.addCause(named: "Red Wine")
      log.save(
        Migraine(
          start: .now.addingTimeInterval(-90000), end: .now.addingTimeInterval(-1200),
          timeZone: .current, causeIDs: Set([wine, CommonCause.poorSleep.id].compactMap(\.self))))
    }
    return store
  }

  private func show(_ view: some View) async throws -> UIWindow {
    let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
    let window = UIWindow(windowScene: scene)
    window.rootViewController = UIHostingController(rootView: view)
    window.makeKeyAndVisible()
    try await Task.sleep(for: .seconds(2))
    window.layoutIfNeeded()
    return window
  }

  private func capture(_ window: UIWindow, _ name: String) {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let data = UIGraphicsImageRenderer(bounds: window.bounds, format: format)
      .jpegData(withCompressionQuality: 0.7) { _ in
        window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
      }
    let text = Array(data.base64EncodedString())
    print("CAPTURE-BEGIN \(name)")
    for start in stride(from: 0, to: text.count, by: 1000) {
      print("CAPTURE " + String(text[start..<min(start + 1000, text.count)]))
    }
    print("CAPTURE-END \(name)")
  }
}

extension UIView {
  fileprivate func firstDescendant<View: UIView>(_ type: View.Type) -> View? {
    for subview in subviews {
      if let match = subview as? View ?? subview.firstDescendant(type) { return match }
    }
    return nil
  }
}
