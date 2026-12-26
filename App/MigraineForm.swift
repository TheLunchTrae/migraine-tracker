import MigraineTrackerCore
import SwiftUI

struct MigraineForm: View {
  private let original: Migraine
  private let isNew: Bool

  @Environment(MigraineStore.self) private var store
  @Environment(\.dismiss) private var dismiss
  @State private var migraine: Migraine
  @State private var now = Date.now
  @State private var isConfirmingDeletion = false
  @State private var saveFailed = false

  init(migraine: Migraine, isNew: Bool) {
    original = migraine
    self.isNew = isNew
    _migraine = State(initialValue: migraine)
  }

  var body: some View {
    NavigationStack {
      Form {
        times
        Section {
          Picker("Pain (1–10)", selection: $migraine.painLevel) {
            Text("Not Rated").tag(Int?.none)
            ForEach(Migraine.painLevels, id: \.self) { level in
              Text(level, format: .number).tag(Int?.some(level))
            }
          }
          NavigationLink {
            CausePicker(selection: $migraine.causeIDs)
          } label: {
            LabeledContent("Causes", value: causeNames)
          }
        }
        medication
        if !isNew {
          Section {
            Button("Delete Migraine", role: .destructive) { isConfirmingDeletion = true }
              .confirmationDialog(
                "Delete this migraine?", isPresented: $isConfirmingDeletion,
                titleVisibility: .visible
              ) {
                Button("Delete Migraine", role: .destructive) {
                  saveAndDismiss { $0.deleteMigraine(migraine.id) }
                }
              }
          }
        }
      }
      .navigationTitle(isNew ? "New Migraine" : "Edit Migraine")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(role: .cancel) { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save", systemImage: "checkmark", role: .confirm) {
            saveAndDismiss { $0.save(migraine) }
          }
          .disabled(!migraine.hasValidTimes)
        }
      }
    }
    .environment(\.timeZone, migraine.timeZone)
    .interactiveDismissDisabled(migraine != original)
    .saveFailureAlert(isPresented: $saveFailed)
  }

  private var times: some View {
    Section {
      DatePicker("Start", selection: $migraine.start, in: ...max(now, migraine.start))
      Toggle("Still Going", isOn: isStillGoing)
      if migraine.end != nil {
        DatePicker("End", selection: end, in: ...max(now, end.wrappedValue))
      }
    } footer: {
      if !migraine.hasValidTimes {
        Text("The end has to be after the start.")
      } else if migraine.timeZone.secondsFromGMT(for: migraine.start)
        != TimeZone.current.secondsFromGMT(for: migraine.start)
      {
        Text("Times are in \(timeZoneName), where you logged this migraine.")
      }
    }
  }

  private var medication: some View {
    Section("Medication") {
      ForEach($migraine.doses) { $dose in
        let name = medicationName(dose.medicationID)
        NavigationLink {
          DoseForm(name: name, dose: $dose)
        } label: {
          LabeledContent(name) {
            VStack(alignment: .trailing) {
              Text(
                dose.time,
                format: Date.FormatStyle(timeZone: migraine.timeZone).month().day().hour().minute())
              if let amount = dose.amount { Text(amount.text) }
            }
          }
        }
      }
      .onDelete { migraine.doses.remove(atOffsets: $0) }
      NavigationLink("Add Medication") {
        MedicationPicker(inUse: Set(migraine.doses.map(\.medicationID))) {
          guard let log = store.log else { return }
          migraine.doses.append(log.newDose(of: $0, in: migraine, now: .now))
        }
      }
    }
  }

  /// Has a fallback because the End picker can read it once more while Still Going removes it.
  private var end: Binding<Date> {
    Binding {
      migraine.end ?? now
    } set: {
      migraine.end = $0
    }
  }

  private var isStillGoing: Binding<Bool> {
    Binding {
      migraine.end == nil
    } set: { isStillGoing in
      now = .now
      migraine.end = isStillGoing ? nil : now
    }
  }

  private var causeNames: String {
    let names = store.log?.items(migraine.causeIDs, in: .cause).map(\.name) ?? []
    return names.isEmpty ? "None" : names.formatted(.list(type: .and))
  }

  private func medicationName(_ id: ItemID) -> String {
    store.log?.items([id], in: .medication).first?.name ?? ""
  }

  private var timeZoneName: String {
    migraine.timeZone.localizedName(for: .generic, locale: .current)
      ?? migraine.timeZoneIdentifier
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

extension View {
  func saveFailureAlert(isPresented: Binding<Bool>) -> some View {
    alert("Couldn’t Save", isPresented: isPresented) {
    } message: {
      Text("Nothing was changed. Try again.")
    }
  }
}
