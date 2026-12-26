import MigraineTrackerCore
import SwiftUI

struct ReliefView: View {
  let title: String
  let relief: Relief
  let trend: [Totals.ReliefPoint]
  let interval: TrendInterval
  let timeZone: TimeZone

  var body: some View {
    List {
      Section {
        ReliefRows(relief: relief)
      }
      if trends.isEmpty {
        Section {
          Text("Charts appear once your answers cover more than one \(interval.name.lowercased()).")
            .foregroundStyle(.secondary)
        }
      }
      ForEach(trends) { trend in
        Section {
          ReliefChart(trend: trend, points: self.trend, timeZone: timeZone)
        } header: {
          Text(trend.title)
        } footer: {
          Text("Each point covers up to a \(interval.name.lowercased()). Gaps have no answers.")
        }
      }
    }
    .navigationTitle(title)
    .navigationBarTitleDisplayMode(.inline)
  }

  /// One point alone doesn't show a change.
  private var trends: [ReliefTrend] {
    ReliefTrend.allCases.filter { reliefTrend in
      trend.count { !reliefTrend.values(in: $0.relief).isEmpty } > 1
    }
  }
}

struct ReliefRows: View {
  let relief: Relief

  var body: some View {
    if let helped = relief.helped {
      LabeledContent("Helped", value: helped.summary)
    }
    if let pain = relief.pain {
      row("Average Pain Before", value: pain.before.painText, doseCount: pain.doseCount)
      row("Average Pain After", value: pain.after.painText, doseCount: pain.doseCount)
      row("Average Change", value: changeText(pain.change), doseCount: pain.doseCount)
    }
    if let time = relief.timeToRelief {
      row(
        "Typical Time to Relief", value: time.typicalMinutes.durationText,
        doseCount: time.doseCount)
    }
  }

  private func row(_ title: String, value: String, doseCount: Int) -> some View {
    LabeledContent {
      Text(value)
    } label: {
      Text(title)
      Text("From \(countText(doseCount, "dose"))")
    }
  }

  private func changeText(_ change: Double) -> String {
    let size = abs(change).painText
    if size == 0.0.painText { return "None" }
    return change < 0 ? "\(size) lower" : "\(size) higher"
  }
}

extension Relief.Helped {
  /// Such as "3 of 4 doses (75%)".
  var summary: String {
    let percent = share.formatted(.percent.precision(.fractionLength(0)))
    return "\(helpedCount) of \(countText(doseCount, "dose")) (\(percent))"
  }
}

extension Double {
  var painText: String { formatted(.number.precision(.fractionLength(0...1))) }
}

extension Int {
  /// This many minutes, such as "1 hr, 30 min".
  var durationText: String {
    Duration.seconds(self * 60)
      .formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
  }
}
