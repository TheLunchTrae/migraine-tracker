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
        Picker("Helped", selection: $dose.helped) {
          Text("Not Sure").tag(Bool?.none)
          Text("Yes").tag(Bool?.some(true))
          Text("No").tag(Bool?.some(false))
        }
        PainSlider(title: "Pain Before", levels: Migraine.painLevels, level: $dose.painBefore)
        if dose.helped == true {
          PainSlider(title: "Pain After", levels: Dose.painLevelsAfter, level: $dose.painAfter)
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
}
