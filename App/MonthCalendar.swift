import MigraineTrackerCore
import SwiftUI
import UIKit

/// SwiftUI's calendar can't mark days, so this wraps UIKit's.
struct MonthCalendar: UIViewRepresentable {
  let markedDays: Set<CalendarDay>
  let today: CalendarDay
  @Binding var selectedDay: CalendarDay

  func makeCoordinator() -> Coordinator {
    Coordinator(self)
  }

  func makeUIView(context: Context) -> UICalendarView {
    let view = UICalendarView()
    view.calendar = Self.gregorian
    view.delegate = context.coordinator
    view.selectionBehavior = UICalendarSelectionSingleDate(delegate: context.coordinator)
    view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    show(in: view)
    return view
  }

  func updateUIView(_ view: UICalendarView, context: Context) {
    let previous = context.coordinator.calendar
    context.coordinator.calendar = self
    if previous.today != today || previous.selectedDay != selectedDay {
      show(in: view)
    }
    let changedDays = previous.markedDays.symmetricDifference(markedDays)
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
  private func show(in view: UICalendarView) {
    let selection = view.selectionBehavior as? UICalendarSelectionSingleDate
    let earliest = Self.gregorian.date(from: DateComponents(year: 2000)) ?? .distantPast
    let startOfToday = Self.gregorian.date(from: today.components) ?? .now
    let latest = Self.gregorian.date(byAdding: .day, value: 1, to: startOfToday) ?? startOfToday
    let available = DateInterval(start: earliest, end: latest.addingTimeInterval(-1))
    if view.availableDateRange != available {
      selection?.setSelected(nil, animated: false)
      view.availableDateRange = available
    }
    selection?.setSelected(selectedDay.components, animated: false)
  }

  private static var gregorian: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = .current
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
      guard let day = CalendarDay(dateComponents), calendar.markedDays.contains(day) else {
        return nil
      }
      return .default(color: .tintColor, size: .large)
    }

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
