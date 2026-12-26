import MigraineTrackerCore
import SwiftUI

struct DoseForm: View {
  let name: String
  @Binding var dose: Dose

  var body: some View {
    Form {
      Section {
        DatePicker("Time Taken", selection: $dose.time, in: ...max(.now, dose.time))
        AmountPicker(medicationID: dose.medicationID, amount: $dose.amount)
      }
      Section {
        painPicker("Pain Before (1–10)", levels: Migraine.painLevels, selection: $dose.painBefore)
        painPicker("Pain After (1–10)", levels: Dose.painLevelsAfter, selection: $dose.painAfter)
        Picker("Helped", selection: $dose.helped) {
          Text("Not Sure").tag(Bool?.none)
          Text("Yes").tag(Bool?.some(true))
          Text("No").tag(Bool?.some(false))
        }
        if dose.helped == true {
          Picker("Time to Relief", selection: $dose.minutesToRelief) {
            Text("Not Recorded").tag(Int?.none)
            ForEach(Dose.reliefTimes, id: \.self) { minutes in
              Text(
                Duration.seconds(minutes * 60),
                format: .units(allowed: [.hours, .minutes], width: .abbreviated)
              )
              .tag(Int?.some(minutes))
            }
          }
        }
      }
    }
    .navigationTitle(name)
    .navigationBarTitleDisplayMode(.inline)
  }

  private func painPicker(
    _ title: LocalizedStringKey, levels: ClosedRange<Int>, selection: Binding<Int?>
  ) -> some View {
    Picker(title, selection: selection) {
      Text("Not Rated").tag(Int?.none)
      ForEach(levels, id: \.self) { level in
        Group {
          if level == 0 { Text("No Pain") } else { Text(level, format: .number) }
        }
        .tag(Int?.some(level))
      }
    }
  }
}
