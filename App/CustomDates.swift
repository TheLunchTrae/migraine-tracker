import Foundation

/// The dates for custom totals. Until they're chosen, they cover the 30 days up to today.
struct CustomDates {
  private var chosenStart: Date?
  private var chosenEnd: Date?

  func start(now: Date) -> Date { chosenStart ?? now.addingTimeInterval(-29 * 86400) }

  func end(now: Date) -> Date { chosenEnd ?? now }

  mutating func chooseStart(_ start: Date) {
    chosenStart = start
  }

  /// Keeps the start that was showing, which would otherwise move past the chosen end one day.
  mutating func chooseEnd(_ end: Date, now: Date) {
    chosenStart = start(now: now)
    chosenEnd = end
  }
}
