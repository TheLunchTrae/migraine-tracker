import MigraineTrackerCore
import SwiftUI
import Testing
import UIKit

@testable import MigraineTracker

@MainActor
struct ScreenTests {
  @Test func theCalendarMarksDaysWithMigrainesAndFitsTheList() async throws {
    let store = try storeWithSamples()
    let window = try await show(MainView().environment(store))
    let calendar = try #require(window.firstDescendant(UICalendarView.self))
    #expect(calendar.bounds.height > 250)

    let day = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: .now)
    #expect(calendar.delegate?.calendarView?(calendar, decorationFor: day) != nil)
    let treatmentDay = try #require(store.log?.treatments.last?.day)
    let treatmentComponents = DateComponents(
      year: treatmentDay.year, month: treatmentDay.month, day: treatmentDay.day)
    #expect(calendar.delegate?.calendarView?(calendar, decorationFor: treatmentComponents) != nil)
    let distantDay = DateComponents(year: 2001, month: 1, day: 1)
    #expect(calendar.delegate?.calendarView?(calendar, decorationFor: distantDay) == nil)
  }

  @Test func addingKeepsTheTabThatWasShowing() async throws {
    let window = try await show(MainView().environment(try storeWithSamples()))
    let tabs = try #require(window.rootViewController?.firstDescendant(UITabBarController.self))
    let calendar = try #require(tabs.selectedTab)
    let add = try #require(tabs.tabs.last)
    #expect(tabs.presentedViewController == nil)

    if tabs.delegate?.tabBarController?(tabs, shouldSelectTab: add) ?? true {
      tabs.selectedTab = add
      tabs.delegate?.tabBarController?(tabs, didSelectTab: add, previousTab: calendar)
    }
    try await Task.sleep(for: .seconds(1))
    #expect(tabs.selectedTab?.identifier == calendar.identifier)
    #expect(tabs.presentedViewController != nil)
  }

  @Test func theAppAsksAboutANameSiriDidNotKnow() async throws {
    let file = MigraineLogFile(
      url: FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json"))
    let kind = SpokenEntry.Kind.medication(SpokenItem(name: "Ginger"), time: .now)
    try WaitingEntries(beside: file).write(
      SpokenEntry(loggedAt: .now, timeZone: .current, kind: kind))
    let store = MigraineStore(file: file)
    store.read()
    let window = try await show(MainView().environment(store))
    let alert = window.rootViewController?.presentedViewController as? UIAlertController
    #expect(alert?.actions.map(\.title) == ["Add", "Don’t Add"])
  }

  @Test func theCalendarFollowsTheTimeZoneBackADay() async throws {
    func calendar(day: Int, in timeZone: String) throws -> MonthCalendar {
      let today = CalendarDay(year: 2026, month: 12, day: day)
      return MonthCalendar(
        migraineDays: [], treatmentDays: [], today: today,
        timeZone: try #require(TimeZone(identifier: timeZone)),
        selectedDay: .constant(today))
    }
    let window = try await show(calendar(day: 12, in: "America/New_York"))
    let host = try #require(window.rootViewController as? UIHostingController<MonthCalendar>)
    host.rootView = try calendar(day: 11, in: "America/Los_Angeles")
    try await Task.sleep(for: .seconds(1))

    let view = try #require(window.firstDescendant(UICalendarView.self))
    #expect(view.calendar.timeZone.identifier == "America/Los_Angeles")
    let selection = view.selectionBehavior as? UICalendarSelectionSingleDate
    #expect(selection?.selectedDate?.day == 11)
    let lastDay = view.calendar.dateComponents([.month, .day], from: view.availableDateRange.end)
    #expect(lastDay == DateComponents(month: 12, day: 11))
  }

  @Test func migrainesAndTreatmentsLookDifferentOnTheCalendar() async throws {
    let marked: Set = [CalendarDay(year: 2026, month: 12, day: 10)]
    func picture(migraineDays: Set<CalendarDay>, treatmentDays: Set<CalendarDay>) async throws
      -> Data?
    {
      try await self.picture(
        of: MonthCalendar(
          migraineDays: migraineDays, treatmentDays: treatmentDays,
          today: CalendarDay(year: 2026, month: 12, day: 12), timeZone: .gmt,
          selectedDay: .constant(CalendarDay(year: 2026, month: 12, day: 12))))
    }
    let unmarked = try await picture(migraineDays: [], treatmentDays: [])
    #expect(try await picture(migraineDays: [], treatmentDays: []) == unmarked)
    let pictures = [
      unmarked,
      try await picture(migraineDays: marked, treatmentDays: []),
      try await picture(migraineDays: [], treatmentDays: marked),
      try await picture(migraineDays: marked, treatmentDays: marked),
    ]
    #expect(Set(pictures).count == pictures.count)
  }

  @Test func theChartsDrawMigrainesAndPain() async throws {
    let firstDay = CalendarDay(year: 2026, month: 12, day: 10).start(in: .gmt)
    func sampleTotals(migraineCount: Int, painAfter: Int) -> Totals {
      var log = MigraineLog()
      log.logTreatment(
        CommonMedication.eptinezumab.id, on: CalendarDay(year: 2026, month: 12, day: 10))
      for daysLater in 0..<migraineCount {
        let start = firstDay.addingTimeInterval(86400 * Double(daysLater))
        let dose = Dose(
          medicationID: CommonMedication.sumatriptan.id, time: start, helped: true, painBefore: 8,
          painAfter: painAfter)
        log.save(Migraine(start: start, timeZone: .gmt, doses: [dose]))
      }
      return log.totals(
        for: .allTime, now: firstDay.addingTimeInterval(86400 * 4), timeZone: .gmt)
    }
    func migraines(_ count: Int) async throws -> Data? {
      let totals = sampleTotals(migraineCount: count, painAfter: 2)
      let days = try #require(totals.days)
      return try await picture(
        of: MigraineChart(points: totals.migraineTrend, days: days, timeZone: .gmt))
    }
    func pain(after: Int) async throws -> Data? {
      let totals = sampleTotals(migraineCount: 2, painAfter: after)
      return try await picture(
        of: ReliefChart(trend: .pain, points: totals.reliefTrend, timeZone: .gmt))
    }
    let twoMigraines = try await migraines(2)
    #expect(try await migraines(2) == twoMigraines)
    #expect(try await migraines(3) != twoMigraines)
    let lowPain = try await pain(after: 2)
    #expect(try await pain(after: 2) == lowPain)
    #expect(try await pain(after: 6) != lowPain)
  }

  @Test(arguments: [Migraine.painLevels, Dose.painLevelsAfter])
  func painStaysUnratedUntilTheSliderMoves(levels: ClosedRange<Int>) async throws {
    let rating = Rating()
    let window = try await show(
      PainSlider(title: "Pain", levels: levels, level: Bindable(rating).level))
    let slider = try #require(window.firstDescendant(UISlider.self))
    #expect(rating.level == nil)

    func move(to value: Float) {
      slider.setValue(value, animated: false)
      slider.sendActions(for: .valueChanged)
    }
    let oneStep = (slider.maximumValue - slider.minimumValue) / Float(levels.count)
    move(to: slider.minimumValue + oneStep)
    #expect(rating.level == levels.lowerBound)
    move(to: slider.maximumValue)
    #expect(rating.level == levels.upperBound)
    move(to: slider.minimumValue)
    #expect(rating.level == nil)
  }

  private func picture(of view: some View) async throws -> Data? {
    let window = try await show(view)
    return UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
      window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
    }.pngData()
  }

  private func storeWithSamples() throws -> MigraineStore {
    let store = MigraineStore(
      file: MigraineLogFile(
        url: FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json")))
    store.read()
    try store.change { log in
      let wine = log.addItem(named: "Red Wine", to: .cause)
      let ibuprofen = log.addItem(named: "Ibuprofen", to: .medication)
      log.save(
        Migraine(
          start: .now.addingTimeInterval(-90000), timeZone: .current, painLevel: 7,
          causeIDs: Set([wine, CommonCause.poorSleep.id].compactMap(\.self)),
          doses: [ibuprofen].compactMap(\.self).map { Dose(medicationID: $0, time: .now) }))
      for daysAgo in [1, 3] {
        log.logTreatment(
          CommonMedication.eptinezumab.id,
          on: CalendarDay(.now.addingTimeInterval(-86400 * Double(daysAgo)), in: .current))
      }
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
}

@Observable
private final class Rating {
  var level: Int?
}

extension UIView {
  fileprivate func firstDescendant<View: UIView>(_ type: View.Type) -> View? {
    for subview in subviews {
      if let match = subview as? View ?? subview.firstDescendant(type) { return match }
    }
    return nil
  }
}

extension UIViewController {
  fileprivate func firstDescendant<Controller: UIViewController>(_ type: Controller.Type)
    -> Controller?
  {
    for child in children {
      if let match = child as? Controller ?? child.firstDescendant(type) { return match }
    }
    return nil
  }
}
