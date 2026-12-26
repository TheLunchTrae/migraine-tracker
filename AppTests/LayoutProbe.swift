import MigraineTrackerCore
import SwiftUI
import Testing
import UIKit

@testable import MigraineTracker

@MainActor
final class FrameLog: NSObject {
  weak var tabs: UITabBarController?
  var lines: [String] = []
  let began = CACurrentMediaTime()
  @objc func tick() {
    let line =
      "\(tabs?.selectedTab?.title ?? "nil") presented=\(tabs?.view.window?.rootViewController?.presentedViewController != nil)"
    if lines.last?.hasSuffix(line) != true {
      lines.append("\(Int((CACurrentMediaTime() - began) * 1000))ms \(line)")
    }
  }
}

@MainActor
@Suite(.serialized)
struct LayoutProbe {
  @Test func probe() async throws {
    let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
    for style in [UIUserInterfaceStyle.light, .dark] {
      let name = style == .light ? "light" : "dark"
      let window = UIWindow(windowScene: scene)
      window.overrideUserInterfaceStyle = style
      window.rootViewController = UIHostingController(
        rootView: MainView().environment(try sampleStore()))
      window.makeKeyAndVisible()
      try await Task.sleep(for: .seconds(3))
      let root = try #require(window.rootViewController)
      let tabs = try #require(find(root))
      picture(window, "calendar-\(name)")
      if style == .light {
        print(
          "PROBE screen", window.bounds, "tabs", tabs.tabs.map { "\($0.title)|\($0.identifier)" })
        print("PROBE delegate", String(describing: tabs.delegate))
        dump(tabs.view, 0)
        accessibility(tabs.tabBar, 0)
        accessibility(tabs.view, 0)
      }
      let log = FrameLog()
      log.tabs = tabs
      let link = CADisplayLink(target: log, selector: #selector(FrameLog.tick))
      link.add(to: .main, forMode: .common)
      log.lines.append("0ms -- activate")
      let activated = element(labelled: "Add", in: tabs.view)?.accessibilityActivate()
      try await Task.sleep(for: .seconds(2))
      log.lines.append("-- activated=\(String(describing: activated))")
      picture(window, "add-by-activate-\(name)")
      if root.presentedViewController == nil, let add = tabs.tabs.last, let old = tabs.selectedTab {
        let allowed = tabs.delegate?.tabBarController?(tabs, shouldSelectTab: add)
        log.lines.append("-- shouldSelect=\(String(describing: allowed))")
        if allowed ?? true {
          tabs.selectedTab = add
          tabs.delegate?.tabBarController?(tabs, didSelectTab: add, previousTab: old)
        }
        try await Task.sleep(for: .seconds(2))
        picture(window, "add-by-delegate-\(name)")
      }
      link.invalidate()
      print("PROBE frames \(name)", log.lines.joined(separator: " ; "))
      root.dismiss(animated: false)
      try await Task.sleep(for: .seconds(1))
      tabs.selectedTab = tabs.tabs[1]
      try await Task.sleep(for: .seconds(2))
      print("PROBE after choosing Totals", tabs.selectedTab?.title ?? "nil")
      picture(window, "totals-\(name)")
      window.isHidden = true
    }
    try await form(scene)
  }

  private func form(_ scene: UIWindowScene) async throws {
    let window = UIWindow(windowScene: scene)
    let store = try sampleStore()
    let migraine = try #require(store.log?.migraines.first)
    window.rootViewController = UIHostingController(
      rootView: MigraineForm(migraine: migraine, isNew: false).environment(store))
    window.makeKeyAndVisible()
    try await Task.sleep(for: .seconds(2))
    picture(window, "form-light")
    window.isHidden = true
  }

  private func find(_ controller: UIViewController) -> UITabBarController? {
    if let tabs = controller as? UITabBarController { return tabs }
    for child in controller.children { if let match = find(child) { return match } }
    return nil
  }

  private func dump(_ view: UIView, _ depth: Int) {
    guard depth < 14 else { return }
    let name = String(describing: type(of: view))
    if name.localizedCaseInsensitiveContains("tab") || view is UIControl {
      print(
        "PROBE view", depth, name, view.frame, "label", view.accessibilityLabel ?? "-", "gestures",
        view.gestureRecognizers?.count ?? 0)
    }
    view.subviews.forEach { dump($0, depth + 1) }
  }

  private func accessibility(_ object: NSObject, _ depth: Int) {
    guard depth < 12 else { return }
    if object.isAccessibilityElement {
      print(
        "PROBE ax", object.accessibilityLabel ?? "-", "| value", object.accessibilityValue ?? "-",
        "| hint", object.accessibilityHint ?? "-", "| traits", object.accessibilityTraits.rawValue)
    }
    children(of: object).forEach { accessibility($0, depth + 1) }
  }

  private func children(of object: NSObject) -> [NSObject] {
    if let elements = object.accessibilityElements as? [NSObject], !elements.isEmpty {
      return elements
    }
    return (object as? UIView)?.subviews ?? []
  }

  private func element(labelled label: String, in object: NSObject, depth: Int = 0) -> NSObject? {
    if object.isAccessibilityElement, object.accessibilityLabel == label { return object }
    guard depth < 25 else { return nil }
    for child in children(of: object) {
      if let match = element(labelled: label, in: child, depth: depth + 1) { return match }
    }
    return nil
  }

  private func picture(_ window: UIWindow, _ name: String) {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1.5
    let screen = window.windowScene?.screen.bounds ?? window.bounds
    let image = UIGraphicsImageRenderer(bounds: screen, format: format).image { _ in
      for shown in window.windowScene?.windows ?? [window] where !shown.isHidden {
        shown.drawHierarchy(in: shown.frame, afterScreenUpdates: true)
      }
    }
    let text = image.jpegData(compressionQuality: 0.7)?.base64EncodedString() ?? ""
    var rest = Substring(text)
    var part = 0
    while !rest.isEmpty {
      print("PICTURE \(name) \(part) \(rest.prefix(4000))")
      rest = rest.dropFirst(4000)
      part += 1
    }
  }

  private func sampleStore() throws -> MigraineStore {
    let store = MigraineStore(
      file: MigraineLogFile(
        url: FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json")))
    store.read()
    try store.change { log in
      for (daysAgo, pain) in [(0, 7), (2, 5), (8, 8), (15, 4), (23, 6)] {
        let start = Date.now.addingTimeInterval(-86400 * Double(daysAgo) - 7200)
        let dose = Dose(
          medicationID: CommonMedication.sumatriptan.id, time: start, helped: true,
          amount: DoseAmount(strength: 50, unit: .milligrams), painBefore: pain, painAfter: 2,
          minutesToRelief: 45)
        log.save(
          Migraine(
            start: start, end: start.addingTimeInterval(5400), timeZone: .current, painLevel: pain,
            causeIDs: [CommonCause.poorSleep.id], doses: [dose]))
      }
      log.logTreatment(CommonMedication.eptinezumab.id, on: CalendarDay(.now, in: .current))
    }
    return store
  }
}
