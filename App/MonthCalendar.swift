import MigraineTrackerCore
import SwiftUI
import UIKit

/// SwiftUI's calendar can't mark days, so this wraps UIKit's.
struct MonthCalendar: UIViewRepresentable {
  let migraineDays: Set<CalendarDay>
  let treatmentDays: Set<CalendarDay>
  let today: CalendarDay
  let timeZone: TimeZone
  @Binding var selectedDay: CalendarDay

  func makeCoordinator() -> Coordinator {
    Coordinator(self)
  }

  func makeUIView(context: Context) -> UICalendarView {
    let view = UICalendarView()
    view.delegate = context.coordinator
    view.selectionBehavior = UICalendarSelectionSingleDate(delegate: context.coordinator)
    view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    show(in: view, datesChanged: true)
    return view
  }

  func updateUIView(_ view: UICalendarView, context: Context) {
    let previous = context.coordinator.calendar
    context.coordinator.calendar = self
    let datesChanged = previous.today != today || previous.timeZone != timeZone
    if datesChanged || previous.selectedDay != selectedDay {
      show(in: view, datesChanged: datesChanged)
    }
    let changedDays = previous.migraineDays.symmetricDifference(migraineDays)
      .union(previous.treatmentDays.symmetricDifference(treatmentDays))
    if !changedDays.isEmpty {
      view.reloadDecorations(forDateComponents: changedDays.map(\.components), animated: true)
    }
  }

  func sizeThatFits(
    _ proposal: ProposedViewSize, uiView: UICalendarView, context: Context
  ) -> CGSize? {
    guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
    let size = uiView.systemLayoutSizeFitting(
      CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
      withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel)
    return CGSize(width: width, height: size.height)
  }

  /// UIKit raises an exception for a selection outside the available dates, so the selection is
  /// cleared while they change.
  private func show(in view: UICalendarView, datesChanged: Bool) {
    let selection = view.selectionBehavior as? UICalendarSelectionSingleDate
    if datesChanged {
      let gregorian = gregorian
      let earliest = gregorian.date(from: DateComponents(year: 2000)) ?? .distantPast
      let startOfToday = gregorian.date(from: today.components) ?? .now
      let tomorrow = gregorian.date(byAdding: .day, value: 1, to: startOfToday) ?? startOfToday
      selection?.setSelected(nil, animated: false)
      view.calendar = gregorian
      view.availableDateRange = DateInterval(
        start: earliest, end: tomorrow.addingTimeInterval(-1))
    }
    selection?.setSelected(selectedDay.components, animated: false)
  }

  private var gregorian: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = .current
    calendar.timeZone = timeZone
    calendar.firstWeekday = Calendar.current.firstWeekday
    return calendar
  }

  @MainActor
  final class Coordinator: NSObject, UICalendarViewDelegate, UICalendarSelectionSingleDateDelegate {
    var calendar: MonthCalendar

    init(_ calendar: MonthCalendar) {
      self.calendar = calendar
    }

    func calendarView(
      _ calendarView: UICalendarView, decorationFor dateComponents: DateComponents
    ) -> UICalendarView.Decoration? {
      guard let day = CalendarDay(dateComponents) else { return nil }
      let treatmentImage = UIImage(systemName: "pills.fill")
      return switch (calendar.migraineDays.contains(day), calendar.treatmentDays.contains(day)) {
      case (true, false): .default(color: .tintColor, size: .large)
      case (false, true): .image(treatmentImage, color: .secondaryLabel, size: .large)
      case (true, true):
        .image(Self.migraineAndTreatmentImage, color: .tintColor, size: .large)
      case (false, false): nil
      }
    }

    /// One image in one color, because a custom view with both symbols isn't shown.
    private static let migraineAndTreatmentImage: UIImage = {
      let configuration = UIImage.SymbolConfiguration(textStyle: .caption2, scale: .small)
      let symbols = ["circle.fill", "pills.fill"].compactMap {
        UIImage(systemName: $0, withConfiguration: configuration)
      }
      let spacing: CGFloat = 2
      let size = CGSize(
        width: symbols.map(\.size.width).reduce(spacing, +),
        height: symbols.map(\.size.height).max() ?? 0)
      return UIGraphicsImageRenderer(size: size).image { _ in
        var x: CGFloat = 0
        for symbol in symbols {
          symbol.draw(at: CGPoint(x: x, y: (size.height - symbol.size.height) / 2))
          x += symbol.size.width + spacing
        }
      }
      .withRenderingMode(.alwaysTemplate)
    }()

    func dateSelection(
      _ selection: UICalendarSelectionSingleDate, didSelectDate dateComponents: DateComponents?
    ) {
      if let day = dateComponents.flatMap(CalendarDay.init) {
        calendar.selectedDay = day
      }
    }

    func dateSelection(
      _ selection: UICalendarSelectionSingleDate, canSelectDate dateComponents: DateComponents?
    ) -> Bool {
      dateComponents != nil
    }
  }
}

extension CalendarDay {
  fileprivate init?(_ components: DateComponents) {
    guard let year = components.year, let month = components.month, let day = components.day
    else { return nil }
    self.init(year: year, month: month, day: day)
  }

  fileprivate var components: DateComponents {
    DateComponents(year: year, month: month, day: day)
  }
}
