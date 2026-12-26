import MigraineTrackerCore
import SwiftUI

struct DoseForm: View {
  let name: String
  @Binding var dose: Dose

  var body: some View {
    Form {
      DatePicker("Time Taken", selection: $dose.time, in: ...max(.now, dose.time))
      AmountPicker(medicationID: dose.medicationID, amount: $dose.amount)
      Picker("Helped", selection: $dose.helped) {
        Text("Not Sure").tag(Bool?.none)
        Text("Yes").tag(Bool?.some(true))
        Text("No").tag(Bool?.some(false))
      }
    }
    .navigationTitle(name)
    .navigationBarTitleDisplayMode(.inline)
  }
}
