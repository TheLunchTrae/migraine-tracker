import SwiftUI

struct PainSlider: View {
  let title: LocalizedStringResource
  let levels: ClosedRange<Int>
  @Binding var level: Int?

  var body: some View {
    VStack {
      ViewThatFits(in: .horizontal) {
        HStack {
          Text(title).accessibilityHidden(true)
          Spacer()
          rating
        }
        VStack(alignment: .leading) {
          Text(title).accessibilityHidden(true)
          rating
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      slider
    }
  }

  private var rating: some View {
    HStack {
      ratingText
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
    .frame(minHeight: 44)
  }

  private var slider: some View {
    Slider(
      value: Binding {
        Double(position)
      } set: {
        move(to: Int($0.rounded()))
      },
      in: Double(unratedPosition)...Double(levels.upperBound), step: 1
    ) {
      Text(title)
    }
    .opacity(level == nil ? 0.5 : 1)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(title))
    .accessibilityValue(ratingText)
    .accessibilityAdjustableAction { direction in
      switch direction {
      case .increment: move(to: position + 1)
      case .decrement: move(to: position - 1)
      @unknown default: break
      }
    }
  }

  /// A place of its own to the left of the lowest level, so that choosing that level moves the
  /// slider. A touch that doesn't move it may not be reported.
  private var unratedPosition: Int { levels.lowerBound - 1 }

  private var position: Int { level ?? unratedPosition }

  private func move(to position: Int) {
    level = position <= unratedPosition ? nil : min(position, levels.upperBound)
  }

  private var ratingText: Text {
    switch level {
    case nil: Text("Not Rated")
    case 0: Text("No Pain")
    case let level?: Text("\(level) of \(levels.upperBound)")
    }
  }
}
