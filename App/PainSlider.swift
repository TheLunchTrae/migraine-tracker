import SwiftUI

/// Not rated until someone touches the slider, and again once they clear it.
struct PainSlider: View {
  let title: LocalizedStringResource
  let levels: ClosedRange<Int>
  @Binding var level: Int?

  var body: some View {
    VStack {
      HStack {
        Text(title).accessibilityHidden(true)
        Spacer()
        levelText
          .foregroundStyle(level == nil ? .secondary : .primary)
          .monospacedDigit()
          .accessibilityHidden(true)
        if level != nil {
          Button("Clear \(title)", systemImage: "xmark.circle.fill") { level = nil }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
        }
      }
      .frame(minHeight: 28)
      slider
    }
  }

  private var slider: some View {
    Slider(value: position, in: Double(levels.lowerBound)...Double(levels.upperBound), step: 1) {
      Text(title)
    } minimumValueLabel: {
      Text(levels.lowerBound, format: .number)
    } maximumValueLabel: {
      Text(levels.upperBound, format: .number)
    } onEditingChanged: { _ in
      // Choosing the lowest level doesn't move the slider, so it never sets a position.
      if level == nil { level = levels.lowerBound }
    }
    .opacity(level == nil ? 0.5 : 1)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(title))
    .accessibilityValue(levelText)
    .accessibilityAdjustableAction { direction in
      switch direction {
      case .increment: step(by: 1)
      case .decrement: step(by: -1)
      @unknown default: break
      }
    }
  }

  private var position: Binding<Double> {
    Binding {
      Double(level ?? levels.lowerBound)
    } set: {
      level = Int($0.rounded())
    }
  }

  private var levelText: Text {
    switch level {
    case nil: Text("Not Rated")
    case 0: Text("No Pain")
    case let level?: Text(level, format: .number)
    }
  }

  private func step(by change: Int) {
    let next = level.map { $0 + change } ?? levels.lowerBound
    level = min(max(next, levels.lowerBound), levels.upperBound)
  }
}
