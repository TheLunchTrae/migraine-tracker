import MigraineTrackerCore
import SwiftUI

/// Rows for recording how much was taken.
struct AmountPicker: View {
  @Binding var amount: DoseAmount?

  private enum Choice: Hashable {
    case notRecorded
    case strength(Double)
    case other
  }

  private let medication: CommonMedication?
  @State private var choice: Choice
  @State private var otherStrength: String
  @State private var otherUnit: DoseAmount.Unit
  /// Kept apart from the amount, which is nil while another amount is being typed.
  @State private var count: Int

  init(medicationID: ItemID, amount: Binding<DoseAmount?>) {
    _amount = amount
    let medication = CommonMedication(rawValue: medicationID.rawValue)
    self.medication = medication
    let saved = amount.wrappedValue
    let isListed =
      saved.map {
        $0.unit == medication?.unit && medication?.strengths.contains($0.strength) == true
      } ?? false
    let choice: Choice =
      if let saved { isListed ? .strength(saved.strength) : .other } else { .notRecorded }
    _choice = State(initialValue: choice)
    _otherStrength = State(
      initialValue: isListed ? "" : saved?.strength.formatted(.number.grouping(.never)) ?? "")
    _otherUnit = State(initialValue: saved?.unit ?? medication?.unit ?? .milligrams)
    _count = State(initialValue: saved?.count ?? 1)
  }

  var body: some View {
    Picker("Amount", selection: $choice) {
      Text("Not Recorded").tag(Choice.notRecorded)
      ForEach(medication?.strengths ?? [], id: \.self) { strength in
        Text(DoseAmount(strength: strength, unit: medication?.unit ?? .milligrams).text)
          .tag(Choice.strength(strength))
      }
      Text("Other").tag(Choice.other)
    }
    .onChange(of: choice, update)
    if choice == .other {
      TextField("Other Amount", text: $otherStrength)
        .keyboardType(.decimalPad)
        .onChange(of: otherStrength, update)
      Picker("Unit", selection: $otherUnit) {
        ForEach(DoseAmount.Unit.allCases, id: \.self) { Text($0.title).tag($0) }
      }
      .onChange(of: otherUnit, update)
    }
    if choice != .notRecorded {
      Stepper(value: $count, in: 1...max(20, count)) {
        LabeledContent("How Many", value: count, format: .number)
      }
      .onChange(of: count, update)
    }
  }

  private func update() {
    switch choice {
    case .notRecorded:
      amount = nil
    case .strength(let strength):
      amount = DoseAmount(
        strength: strength, unit: medication?.unit ?? .milligrams, count: count)
    case .other:
      let strength = try? Double(otherStrength, format: .number)
      amount = strength.flatMap {
        $0 > 0 ? DoseAmount(strength: $0, unit: otherUnit, count: count) : nil
      }
    }
  }
}

extension DoseAmount {
  /// Such as "50 mg", "2 × 50 mg" or "2 tablets".
  var text: String {
    if unit == .tablets { return Self.text(total, unit) }
    let one = Self.text(strength, unit)
    return count == 1 ? one : "\(count) × \(one)"
  }

  /// The way it's said, such as "50 milligrams".
  var spelledOutText: String {
    guard unit == .milligrams else { return text }
    return total == 1 ? "1 milligram" : "\(total.formatted()) milligrams"
  }

  private static func text(_ value: Double, _ unit: Unit) -> String {
    let number = value.formatted()
    return switch unit {
    case .milligrams: "\(number) mg"
    case .units: value == 1 ? "1 unit" : "\(number) units"
    case .tablets: value == 1 ? "1 tablet" : "\(number) tablets"
    }
  }
}

extension DoseAmount.Unit {
  fileprivate var title: String {
    switch self {
    case .milligrams: "mg"
    case .units: "Units"
    case .tablets: "Tablets"
    }
  }
}
