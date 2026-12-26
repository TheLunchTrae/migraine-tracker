import Foundation
import Testing

@testable import MigraineTracker

struct CustomDatesTests {
  private let monday = Date(timeIntervalSince1970: 1_797_000_000)
  private var friday: Date { monday.addingTimeInterval(4 * 86400) }

  @Test func datesThatWereNotChosenFollowToday() {
    var dates = CustomDates()
    #expect(dates.end(now: monday) == monday)
    #expect(dates.end(now: friday) == friday)
    #expect(dates.start(now: friday) > dates.start(now: monday))

    let start = monday.addingTimeInterval(-10 * 86400)
    dates.chooseStart(start)
    #expect(dates.start(now: friday) == start)
    #expect(dates.end(now: friday) == friday)
  }

  @Test func choosingTheEndKeepsTheStartThatWasShowing() {
    var dates = CustomDates()
    let start = dates.start(now: monday)
    dates.chooseEnd(monday, now: monday)
    let muchLater = monday.addingTimeInterval(90 * 86400)
    #expect(dates.start(now: muchLater) == start)
    #expect(dates.end(now: muchLater) == monday)
  }
}
