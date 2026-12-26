import Foundation

/// The totals to show now and after each of the next midnights, worked out ahead because the log
/// can't be read while the phone is locked. A saved change makes it out of date.
public struct TotalsTimeline: Equatable, Sendable {
  public enum Content: Equatable, Sendable {
    case totals(Totals)
    case nothingLogged
    case logUnreadable
    case logSavedByNewerVersion
    /// The days worked out ahead have run out.
    case outOfDate
  }

  public struct Entry: Equatable, Sendable {
    /// Shown from this moment until the next entry's.
    public let date: Date
    public let content: Content
  }

  private static let daysAhead = 7
  private static let retryInterval: TimeInterval = 30 * 60

  public let entries: [Entry]
  /// When to make a new timeline. The later entries are for when that can't happen in time.
  public let refreshDate: Date

  /// The file is nil when the app and its widgets have nowhere to share one.
  public init(file: MigraineLogFile?, period: TotalsPeriod, now: Date, timeZone: TimeZone) {
    do {
      guard let file else {
        self.init(failure: .logUnreadable, now: now)
        return
      }
      self.init(log: try file.read(), period: period, now: now, timeZone: timeZone)
    } catch MigraineLogFile.Failure.savedByNewerVersion {
      self.init(failure: .logSavedByNewerVersion, now: now)
    } catch {
      self.init(failure: .logUnreadable, now: now)
    }
  }

  private init(log: MigraineLog, period: TotalsPeriod, now: Date, timeZone: TimeZone) {
    let today = CalendarDay(now, in: timeZone)
    let midnights = (0...Self.daysAhead).map { today.adding($0, .day).end(in: timeZone) }
    entries =
      ([now] + midnights.dropLast()).map { date in
        let totals = log.totals(for: period, now: date, timeZone: timeZone)
        return Entry(date: date, content: totals.days == nil ? .nothingLogged : .totals(totals))
      }
      + midnights.suffix(1).map { Entry(date: $0, content: .outOfDate) }
    refreshDate = midnights[0]
  }

  private init(failure: Content, now: Date) {
    entries = [Entry(date: now, content: failure)]
    refreshDate = now.addingTimeInterval(Self.retryInterval)
  }
}
