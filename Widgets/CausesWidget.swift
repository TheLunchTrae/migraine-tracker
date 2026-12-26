import MigraineTrackerCore
import SwiftUI
import WidgetKit

struct CausesWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(
      kind: "Causes", intent: ChoosePeriodIntent.self, provider: TotalsProvider()
    ) { entry in
      TotalsWidgetView(title: "Causes", systemImage: "list.number", entry: entry) {
        CauseFigures(causes: $0.causes)
      }
    }
    .configurationDisplayName("Common Causes")
    .description("The causes you chose for the most migraines.")
    .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular])
  }
}

private struct CauseFigures: View {
  let causes: [Totals.Cause]

  @Environment(\.widgetFamily) private var family

  var body: some View {
    RankedRows(elements: causes) { cause in
      let count = countText(cause.migraineCount, "migraine")
      FigureRow(
        name: cause.item.name, figure: isNarrow ? cause.migraineCount.formatted() : count
      )
      .font(family == .accessoryRectangular ? .caption : .subheadline)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Text("\(cause.item.name), \(count)"))
    }
  }

  private var isNarrow: Bool {
    family == .systemSmall || family == .accessoryRectangular
  }
}
