import MigraineTrackerCore
import SwiftUI

struct TreatmentForm: View {
  let name: String
  private let original: Treatment

  @Environment(MigraineStore.self) private var store
  @Environment(\.dismiss) private var dismiss
  @State private var treatment: Treatment
  @State private var saveFailed = false

  init(treatment: Treatment, name: String) {
    self.name = name
    original = treatment
    _treatment = State(initialValue: treatment)
  }

  var body: some View {
    NavigationStack {
      Form {
        Section {
          AmountPicker(medicationID: treatment.medicationID, amount: $treatment.amount)
        }
        Section {
          Button("Delete Treatment", role: .destructive) {
            saveAndDismiss { $0.deleteTreatment(treatment.id) }
          }
        }
      }
      .navigationTitle(name)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(role: .cancel) { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save", systemImage: "checkmark", role: .confirm) {
            saveAndDismiss { $0.setAmount(treatment.amount, ofTreatment: treatment.id) }
          }
        }
      }
    }
    .interactiveDismissDisabled(treatment != original)
    .saveFailureAlert(isPresented: $saveFailed)
  }

  private func saveAndDismiss(_ change: (inout MigraineLog) -> Void) {
    do {
      try store.change(change)
      dismiss()
    } catch {
      saveFailed = true
    }
  }
}
