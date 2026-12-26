import MigraineTrackerCore
import SwiftUI
import WidgetKit

struct MigrainesWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(
      kind: "Migraines", intent: ChoosePeriodIntent.self, provider: TotalsProvider()
    ) { entry in
      TotalsWidgetView(title: "Migraines", systemImage: "brain.head.profile", entry: entry) {
        MigraineFigures(totals: $0, period: entry.period)
      }
    }
    .configurationDisplayName("Migraines")
    .description("How many migraines you had, and how many on average.")
    .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
  }
}

private struct MigraineFigures: View {
  let totals: Totals
  let period: WidgetPeriod

  @Environment(\.widgetFamily) private var family

  var body: some View {
    switch family {
    case .accessoryInline:
      Text("\(countText(totals.migraineCount, "migraine")), \(period.title)")
    case .accessoryRectangular:
      VStack(alignment: .leading, spacing: 0) {
        Text(countText(totals.migraineCount, "migraine"))
          .font(.headline)
          .widgetAccentable()
        mainAverage
      }
      .lineLimit(1)
      .minimumScaleFactor(0.7)
    case .systemMedium:
      HStack(alignment: .top, spacing: 20) {
        count
        ViewThatFits(in: .vertical) {
          averages
          mainAverage
        }
      }
    default:
      ViewThatFits(in: .vertical) {
        VStack(alignment: .leading, spacing: 2) {
          count
          mainAverage
        }
        count
      }
    }
  }

  private var count: some View {
    Text(totals.migraineCount.formatted())
      .font(.largeTitle.bold())
      .lineLimit(1)
      .minimumScaleFactor(0.5)
      .widgetAccentable()
      .accessibilityLabel(Text(countText(totals.migraineCount, "migraine")))
  }

  @ViewBuilder
  private var mainAverage: some View {
    if let unit = totals.mainAverageUnit, let average = totals.averageMigraines(per: unit) {
      averageRow(unit, average)
        .font(.caption)
    } else {
      tooFewDays
    }
  }

  @ViewBuilder
  private var averages: some View {
    if totals.mainAverageUnit == nil {
      tooFewDays
    } else {
      VStack(alignment: .leading, spacing: 2) {
        ForEach(Totals.AverageUnit.allCases, id: \.self) { unit in
          if let average = totals.averageMigraines(per: unit) {
            averageRow(unit, average)
          }
        }
      }
      .font(.subheadline)
    }
  }

  private func averageRow(_ unit: Totals.AverageUnit, _ average: Double) -> some View {
    FigureRow(name: unit.title, figure: averageText(average))
      .accessibilityElement(children: .combine)
  }

  private var tooFewDays: some View {
    Text("Averages need at least \(Totals.AverageUnit.day.minimumDayCount) days.")
      .font(.caption)
      .foregroundStyle(.secondary)
      .lineLimit(2)
      .minimumScaleFactor(0.7)
  }
}
