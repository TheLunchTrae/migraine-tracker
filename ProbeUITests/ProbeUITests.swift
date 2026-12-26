import UIKit
import XCTest

@MainActor
final class ProbeUITests: XCTestCase {
  func testWalk() throws {
    let app = launch()
    print("PROBE tree", app.debugDescription)
    let add = app.buttons["Add"].firstMatch
    describe(app, "start")
    picture("1-calendar")
    add.tap()
    sleep(2)
    describe(app, "after +")
    print("PROBE choices", app.debugDescription)
    picture("2-choices")
    tap(app, "Migraine")
    sleep(2)
    picture("3-new-migraine")
    print("PROBE form buttons", app.buttons.allElementsBoundByIndex.map(\.label))
    close(app)
    describe(app, "after closing form")
    add.tap()
    sleep(1)
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.12)).tap()
    sleep(1)
    describe(app, "after tapping outside")
    app.buttons["Totals"].firstMatch.tap()
    sleep(1)
    describe(app, "totals")
    picture("4-totals")
    add.tap()
    sleep(1)
    describe(app, "after + on totals")
    picture("5-choices-on-totals")
    tap(app, "Treatment")
    sleep(2)
    picture("6-treatment")
    close(app)
    describe(app, "after closing treatment")
    app.swipeUp()
    sleep(1)
    describe(app, "scrolled")
    picture("7-scrolled")
    print("PROBE scrolled tree", app.tabBars.firstMatch.debugDescription)
    if add.isHittable {
      add.tap()
      sleep(1)
      picture("8-choices-scrolled")
    }
  }

  func testFlash() {
    let app = launch()
    let add = app.buttons["Add"].firstMatch
    for _ in 0..<3 {
      add.tap()
      sleep(1)
      app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.12)).tap()
      sleep(1)
    }
    describe(app, "after three taps")
  }

  private func launch() -> XCUIApplication {
    continueAfterFailure = true
    let app = XCUIApplication()
    app.launchArguments = ["-probe"]
    app.launch()
    XCTAssertTrue(app.buttons["Add"].firstMatch.waitForExistence(timeout: 20))
    sleep(2)
    return app
  }

  private func describe(_ app: XCUIApplication, _ moment: String) {
    print("PROBE", moment, "| red tab", app.staticTexts["probe"].firstMatch.label)
    for name in ["Calendar", "Totals", "Add"] {
      let button = app.buttons[name].firstMatch
      if button.exists {
        print(
          "PROBE", moment, "|", name, "selected", button.isSelected, "hittable", button.isHittable,
          "frame", button.frame)
      } else {
        print("PROBE", moment, "|", name, "missing")
      }
    }
  }

  private func tap(_ app: XCUIApplication, _ label: String) {
    let button = app.buttons[label].firstMatch
    XCTAssertTrue(button.exists, label)
    if button.exists { button.tap() }
  }

  private func close(_ app: XCUIApplication) {
    for label in ["Cancel", "Close"] where app.buttons[label].firstMatch.exists {
      app.buttons[label].firstMatch.tap()
      break
    }
    sleep(1)
  }

  private func picture(_ name: String) {
    let image = XCUIScreen.main.screenshot().image
    let size = CGSize(width: image.size.width, height: image.size.height)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1.5
    let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in
      image.draw(in: CGRect(origin: .zero, size: size))
    }
    let text = small.jpegData(compressionQuality: 0.7)?.base64EncodedString() ?? ""
    var rest = Substring(text)
    var part = 0
    while !rest.isEmpty {
      print("PICTURE \(name) \(part) \(rest.prefix(4000))")
      rest = rest.dropFirst(4000)
      part += 1
    }
  }
}
