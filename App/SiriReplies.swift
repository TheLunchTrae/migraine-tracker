import Foundation
import MigraineTrackerCore

/// Why Siri couldn't log something. Nothing is saved.
enum SiriFailure: Error, Equatable, CustomLocalizedStringResourceConvertible {
  case notSaved
  case inFuture
  case endNotAfterStart
  case endWithoutStart
  case amountNotAboveZero
  case amountNeedsUnit

  var localizedStringResource: LocalizedStringResource {
    switch self {
    case .notSaved: "That couldn’t be saved. Open the app to log it."
    case .inFuture: "That time hasn’t happened yet, so nothing was logged."
    case .endNotAfterStart: "The end has to be after the start, so nothing was logged."
    case .endWithoutStart: "A migraine that has ended needs a start too, so nothing was logged."
    case .amountNotAboveZero: "The amount has to be above zero, so nothing was logged."
    case .amountNeedsUnit:
      "The medication already has a dose. Set a unit to use another amount. Nothing was logged."
    }
  }
}

/// Wording the replies share.
enum SiriReplies {
  /// Said when an entry waits, whether for the phone to be unlocked or for an answer in the app.
  static let waiting = "Open the app to finish adding it to your log."

  /// Such as "at 2:00 PM", with the date unless it's today.
  static func moment(_ date: Date, in timeZone: TimeZone, now: Date) -> String {
    let isToday = CalendarDay(date, in: timeZone) == CalendarDay(now, in: timeZone)
    let text = date.formatted(
      Date.FormatStyle(date: isToday ? .omitted : .long, time: .shortened, timeZone: timeZone))
    return isToday ? "at \(text)" : "on \(text)"
  }
}

extension MigraineStore {
  /// Adds an entry, or throws a `SiriFailure` for Siri to say.
  func addFromSiri(_ entry: SpokenEntry) throws -> Outcome {
    guard entry.time <= entry.loggedAt else { throw SiriFailure.inFuture }
    do {
      return try add(entry)
    } catch {
      throw SiriFailure.notSaved
    }
  }
}
