import Foundation
import MigraineTrackerCore
import WidgetKit

struct TotalsEntry: TimelineEntry {
  let date: Date
  let period: WidgetPeriod
  let content: TotalsTimeline.Content
  var isPlaceholder = false
}

struct TotalsProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> TotalsEntry {
    var entry = sample(.pastMonth)
    entry.isPlaceholder = true
    return entry
  }

  func snapshot(for configuration: ChoosePeriodIntent, in context: Context) async -> TotalsEntry {
    if context.isPreview { return sample(configuration.period) }
    let now = Date.now
    return entries(totalsTimeline(for: configuration.period, now: now), configuration.period).first
      ?? TotalsEntry(date: now, period: configuration.period, content: .logUnreadable)
  }

  func timeline(
    for configuration: ChoosePeriodIntent, in context: Context
  ) async -> Timeline<TotalsEntry> {
    let totals = totalsTimeline(for: configuration.period, now: .now)
    return Timeline(
      entries: entries(totals, configuration.period), policy: .after(totals.refreshDate))
  }

  private func totalsTimeline(for period: WidgetPeriod, now: Date) -> TotalsTimeline {
    TotalsTimeline(
      file: .shared, period: period.totalsPeriod, now: now, timeZone: .current)
  }

  private func entries(_ timeline: TotalsTimeline, _ period: WidgetPeriod) -> [TotalsEntry] {
    timeline.entries.map { TotalsEntry(date: $0.date, period: period, content: $0.content) }
  }

  private func sample(_ period: WidgetPeriod) -> TotalsEntry {
    let now = Date.now
    let totals = MigraineLog.sample(now: now, timeZone: .current)
      .totals(for: period.totalsPeriod, now: now, timeZone: .current)
    return TotalsEntry(date: now, period: period, content: .totals(totals))
  }
}
