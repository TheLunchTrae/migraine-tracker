import MigraineTrackerCore
import SwiftUI

struct MigraineRow: View {
  let migraine: Migraine
  let causes: [Item]
  let medications: [Item]

  var body: some View {
    VStack(alignment: .leading) {
      Text(times)
      if let painLevel = migraine.painLevel {
        Text("Pain \(painLevel) of \(Migraine.painLevels.upperBound)")
          .font(.subheadline)
      }
      if !causes.isEmpty {
        Text(causes.map(\.name).formatted(.list(type: .and)))
          .font(.subheadline)
          .foregroundStyle(.secondary)
      }
      if !medications.isEmpty {
        Text("Took \(medications.map(\.name).formatted(.list(type: .and)))")
          .font(.subheadline)
          .foregroundStyle(.secondary)
      }
    }
  }

  private var times: String {
    guard let end = migraine.end, migraine.start < end else {
      let start = migraine.start.formatted(
        Date.FormatStyle(date: .abbreviated, time: .shortened, timeZone: migraine.timeZone))
      return "Since \(start)"
    }
    return Date.IntervalFormatStyle(
      date: .abbreviated, time: .shortened, timeZone: migraine.timeZone
    )
    .format(migraine.start..<end)
  }
}
