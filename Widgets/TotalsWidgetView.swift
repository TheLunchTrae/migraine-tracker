import MigraineTrackerCore
import SwiftUI
import WidgetKit

/// A widget's title and period above its figures, or above why there are none.
struct TotalsWidgetView<Figures: View>: View {
  let title: String
  let systemImage: String
  let entry: TotalsEntry
  @ViewBuilder let figures: (Totals) -> Figures

  @Environment(\.widgetFamily) private var family

  var body: some View {
    hidingPlaceholder
      .privacySensitive()
      .containerBackground(.background, for: .widget)
  }

  /// The placeholder is laid out with sample figures, which must never be seen or read aloud as
  /// someone's own.
  @ViewBuilder
  private var hidingPlaceholder: some View {
    if entry.isPlaceholder {
      layout
        .redacted(reason: .placeholder)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
    } else {
      layout
    }
  }

  @ViewBuilder
  private var layout: some View {
    if family == .accessoryInline {
      details
    } else {
      VStack(alignment: .leading, spacing: family == .accessoryRectangular ? 0 : 6) {
        header
        details
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
  }

  private var header: some View {
    Group {
      if family == .accessoryRectangular {
        Text("\(title), \(entry.period.title)")
          .font(.caption)
      } else {
        VStack(alignment: .leading, spacing: 0) {
          Label(title, systemImage: systemImage)
            .font(.headline)
            .widgetAccentable()
          Text(entry.period.title)
            .font(.caption)
            .foregroundStyle(.secondary)
        }
      }
    }
    .lineLimit(1)
    .minimumScaleFactor(0.7)
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.isHeader)
  }

  @ViewBuilder
  private var details: some View {
    switch entry.content {
    case .totals(let totals):
      figures(totals)
    case .nothingLogged:
      message("Nothing logged yet", "Add a migraine or treatment in \(appName).")
    case .logUnreadable:
      message("Can’t read your log", "Open \(appName) to try again.")
    case .logSavedByNewerVersion:
      message("Update the app", "Your log was saved by a newer version of \(appName).")
    case .outOfDate:
      message("Totals are out of date", "Open \(appName) to update them.")
    }
  }

  private var appName: String { Bundle.main.displayName }

  @ViewBuilder
  private func message(_ summary: String, _ explanation: String) -> some View {
    if family == .accessoryInline {
      Text(summary)
    } else {
      ViewThatFits(in: .vertical) {
        VStack(alignment: .leading, spacing: 2) {
          Text(summary)
            .font(.subheadline)
          Text(explanation)
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        Text(summary)
          .font(.subheadline)
          .minimumScaleFactor(0.7)
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Text("\(summary). \(explanation)"))
    }
  }
}

/// As many rows, from the first, as there's room for.
struct RankedRows<Element: Identifiable, Row: View>: View {
  let elements: [Element]
  @ViewBuilder let row: (Element) -> Row

  var body: some View {
    if elements.isEmpty {
      Text("None in this period.")
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .minimumScaleFactor(0.7)
    } else {
      ViewThatFits(in: .vertical) {
        rows(8)
        rows(6)
        rows(5)
        rows(4)
        rows(3)
        rows(2)
        rows(1)
      }
    }
  }

  private func rows(_ count: Int) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      ForEach(elements.prefix(count)) { row($0) }
    }
  }
}

/// A name with its figure at the other edge.
struct FigureRow: View {
  let name: String
  let figure: String

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 6) {
      Text(name)
        .frame(maxWidth: .infinity, alignment: .leading)
      Text(figure)
        .foregroundStyle(.secondary)
        .layoutPriority(1)
    }
    .lineLimit(1)
    .minimumScaleFactor(0.8)
  }
}
