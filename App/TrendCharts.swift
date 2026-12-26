import Charts
import MigraineTrackerCore
import SwiftUI

struct MigraineChart: View {
  let points: [Totals.MigrainePoint]
  let days: ClosedRange<CalendarDay>
  let timeZone: TimeZone

  @ScaledMetric private var height: CGFloat = 180

  var body: some View {
    Chart(points) { point in
      bar(point)
        .accessibilityLabel(Text(point.days.text(in: timeZone)))
        .accessibilityValue(Text(countText(point.migraineCount, "migraine")))
    }
    .chartXScale(domain: days.dates(in: timeZone))
    .chartYScale(domain: 0...highestCount)
    .chartYAxis {
      AxisMarks(values: wholeCounts)
    }
    .chartYAxisLabel("Migraines")
    .frame(height: height)
    .environment(\.timeZone, timeZone)
  }

  /// Leaves a gap on each side of the bar.
  private func bar(_ point: Totals.MigrainePoint) -> some ChartContent {
    let dates = point.days.dates(in: timeZone)
    let gap = dates.upperBound.timeIntervalSince(dates.lowerBound) * 0.1
    return RectangleMark(
      xStart: .value("Start", dates.lowerBound.addingTimeInterval(gap)),
      xEnd: .value("End", dates.upperBound.addingTimeInterval(-gap)),
      yStart: .value("None", 0),
      yEnd: .value("Migraines", point.migraineCount))
  }

  private var wholeCounts: [Int] {
    Array(stride(from: 0, through: highestCount, by: max(1, highestCount / 4)))
  }

  private var highestCount: Int {
    max(1, points.map(\.migraineCount).max() ?? 1)
  }
}

enum ReliefTrend: CaseIterable, Identifiable {
  case helped
  case pain
  case timeToRelief

  var id: Self { self }

  struct Value: Equatable {
    let series: String
    let amount: Double
    let text: String
  }

  var title: String {
    switch self {
    case .helped: "Doses That Helped"
    case .pain: "Average Pain Before and After"
    case .timeToRelief: "Typical Time to Relief"
    }
  }

  var axisTitle: String {
    switch self {
    case .helped: "Percent"
    case .pain: "Pain (0–10)"
    case .timeToRelief: "Minutes"
    }
  }

  /// Empty when nothing was answered.
  func values(in relief: Relief) -> [Value] {
    switch self {
    case .helped:
      guard let helped = relief.helped else { return [] }
      return [Value(series: "Helped", amount: helped.share * 100, text: helped.summary)]
    case .pain:
      guard let pain = relief.pain else { return [] }
      return [
        Value(series: "Before", amount: pain.before, text: pain.before.painText),
        Value(series: "After", amount: pain.after, text: pain.after.painText),
      ]
    case .timeToRelief:
      guard let time = relief.timeToRelief else { return [] }
      let minutes = time.typicalMinutes
      return [
        Value(series: "Time to Relief", amount: Double(minutes), text: minutes.durationText)
      ]
    }
  }
}

struct ReliefChart: View {
  let trend: ReliefTrend
  let points: [Totals.ReliefPoint]
  let timeZone: TimeZone

  @ScaledMetric private var height: CGFloat = 180

  private struct Mark: Identifiable {
    let id: String
    /// Changes after a gap, so that a line never crosses days without an answer.
    let line: String
    let date: Date
    let days: String
    let value: ReliefTrend.Value
  }

  var body: some View {
    Chart(marks) { mark in
      line(mark)
      point(mark)
    }
    .chartXScale(domain: dates)
    .chartYScale(domain: 0...highestAmount)
    .chartYAxisLabel(trend.axisTitle)
    .chartLegend(trend == .pain ? .visible : .hidden)
    .frame(height: height)
    .environment(\.timeZone, timeZone)
  }

  private func line(_ mark: Mark) -> some ChartContent {
    LineMark(
      x: .value("Date", mark.date), y: .value(trend.axisTitle, mark.value.amount),
      series: .value("Line", mark.line)
    )
    .foregroundStyle(by: .value("Series", mark.value.series))
    .accessibilityHidden(true)
  }

  private func point(_ mark: Mark) -> some ChartContent {
    PointMark(x: .value("Date", mark.date), y: .value(trend.axisTitle, mark.value.amount))
      .foregroundStyle(by: .value("Series", mark.value.series))
      .symbol(by: .value("Series", mark.value.series))
      .accessibilityLabel(Text("\(mark.value.series), \(mark.days)"))
      .accessibilityValue(Text(mark.value.text))
  }

  private var marks: [Mark] {
    var marks: [Mark] = []
    var gapCount = 0
    for (position, point) in points.enumerated() {
      let values = trend.values(in: point.relief)
      if values.isEmpty { gapCount += 1 }
      for value in values {
        marks.append(
          Mark(
            id: "\(value.series) \(position)", line: "\(value.series) \(gapCount)",
            date: middle(of: point.days), days: point.days.text(in: timeZone), value: value))
      }
    }
    return marks
  }

  private var dates: ClosedRange<Date> {
    guard let first = points.first, let last = points.last else { return .now ... .now }
    return (first.days.lowerBound...last.days.upperBound).dates(in: timeZone)
  }

  private var highestAmount: Double {
    switch trend {
    case .helped: 100
    case .pain: Double(Dose.painLevelsAfter.upperBound)
    case .timeToRelief: max(1, marks.map(\.value.amount).max() ?? 1) * 1.1
    }
  }

  private func middle(of days: ClosedRange<CalendarDay>) -> Date {
    let dates = days.dates(in: timeZone)
    let length = dates.upperBound.timeIntervalSince(dates.lowerBound)
    return dates.lowerBound.addingTimeInterval(length / 2)
  }
}

extension ClosedRange<CalendarDay> {
  /// From the start of the first day to the end of the last.
  fileprivate func dates(in timeZone: TimeZone) -> ClosedRange<Date> {
    lowerBound.start(in: timeZone)...upperBound.end(in: timeZone)
  }

  /// Such as "Dec 1 – 26, 2026".
  func text(in timeZone: TimeZone) -> String {
    let first = lowerBound.start(in: timeZone)
    let last = upperBound.start(in: timeZone)
    guard first < last else {
      return first.formatted(
        Date.FormatStyle(date: .abbreviated, time: .omitted, timeZone: timeZone))
    }
    return Date.IntervalFormatStyle(date: .abbreviated, time: .omitted, timeZone: timeZone)
      .format(first..<last)
  }
}

extension TrendInterval {
  var name: String {
    switch self {
    case .day: "Day"
    case .week: "Week"
    case .month: "Month"
    case .year: "Year"
    }
  }
}
