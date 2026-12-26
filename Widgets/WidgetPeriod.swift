import AppIntents
import Foundation
import MigraineTrackerCore

/// The raw values are saved in people's widgets, so they can't change.
enum WidgetPeriod: String, AppEnum {
  case pastWeek
  case pastMonth
  case pastYear
  case allTime

  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Period"
  static let caseDisplayRepresentations: [WidgetPeriod: DisplayRepresentation] = [
    .pastWeek: "Past Week",
    .pastMonth: "Past Month",
    .pastYear: "Past Year",
    .allTime: "All Time",
  ]

  var title: String {
    Self.caseDisplayRepresentations[self].map { String(localized: $0.title) } ?? ""
  }

  var totalsPeriod: TotalsPeriod {
    switch self {
    case .pastWeek: .pastWeek
    case .pastMonth: .pastMonth
    case .pastYear: .pastYear
    case .allTime: .allTime
    }
  }
}

struct ChoosePeriodIntent: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "Choose a Period"

  @Parameter(title: "Period", default: .pastMonth)
  var period: WidgetPeriod
}
