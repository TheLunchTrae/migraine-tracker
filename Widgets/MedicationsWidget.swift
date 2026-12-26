import MigraineTrackerCore
import SwiftUI
import WidgetKit

struct MedicationsWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(
      kind: "Medications", intent: ChoosePeriodIntent.self, provider: TotalsProvider()
    ) { entry in
      TotalsWidgetView(title: "Medications", systemImage: "pills.fill", entry: entry) {
        MedicationFigures(medications: $0.medications)
      }
    }
    .configurationDisplayName("Medications")
    .description("The medications you took most, and how often you said they helped.")
    .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular])
  }
}

private struct MedicationFigures: View {
  let medications: [Totals.Medication]

  @Environment(\.widgetFamily) private var family

  var body: some View {
    RankedRows(elements: medications) { medication in
      VStack(alignment: .leading, spacing: 0) {
        FigureRow(name: medication.item.name, figure: timesTaken(medication))
          .font(family == .accessoryRectangular ? .caption : .subheadline)
        if let helped = medication.relief.helped {
          Text("Helped \(helped.summary)")
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Text(spokenText(medication)))
    }
  }

  private func timesTaken(_ medication: Totals.Medication) -> String {
    family == .systemSmall || family == .accessoryRectangular
      ? medication.timesTaken.formatted() : countText(medication.timesTaken, "time")
  }

  private func spokenText(_ medication: Totals.Medication) -> String {
    let taken = "\(medication.item.name), taken \(countText(medication.timesTaken, "time"))"
    guard let helped = medication.relief.helped else { return taken }
    return "\(taken), helped \(helped.summary)"
  }
}
