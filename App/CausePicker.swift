import MigraineTrackerCore
import SwiftUI

struct CausePicker: View {
  @Binding var selection: Set<CauseID>

  @Environment(MigraineStore.self) private var store
  @State private var isAdding = false
  @State private var renamedCause: Cause?
  @State private var saveFailed = false

  var body: some View {
    List {
      if let log = store.log {
        Section("Your Causes") {
          ForEach(log.customCauses(including: selection)) { cause in
            row(cause)
              .swipeActions {
                Button("Remove", role: .destructive) { remove(cause) }
                Button("Rename") { renamedCause = cause }
              }
          }
          Button("Add Cause", systemImage: "plus") { isAdding = true }
        }
        Section("Common Causes") {
          ForEach(log.commonCauses, content: row)
        }
      }
    }
    .navigationTitle("Causes")
    .sheet(isPresented: $isAdding) {
      CauseNameForm(cause: nil) { selection.insert($0) }
    }
    .sheet(item: $renamedCause) { CauseNameForm(cause: $0) { _ in } }
    .saveFailureAlert(isPresented: $saveFailed)
  }

  private func row(_ cause: Cause) -> some View {
    let isSelected = selection.contains(cause.id)
    return Button {
      selection.formSymmetricDifference([cause.id])
    } label: {
      HStack {
        Text(cause.name)
        Spacer()
        if isSelected {
          Image(systemName: "checkmark")
            .foregroundStyle(.tint)
            .accessibilityHidden(true)
        }
      }
      .contentShape(.rect)
    }
    .foregroundStyle(.primary)
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }

  private func remove(_ cause: Cause) {
    do {
      try store.change { $0.removeCause(cause.id) }
      if store.log?.causes([cause.id]).isEmpty == true {
        selection.remove(cause.id)
      }
    } catch {
      saveFailed = true
    }
  }
}

private struct CauseNameForm: View {
  let cause: Cause?
  let onSave: (CauseID) -> Void

  @Environment(MigraineStore.self) private var store
  @Environment(\.dismiss) private var dismiss
  @FocusState private var isFocused: Bool
  @State private var name: String
  @State private var saveFailed = false

  init(cause: Cause?, onSave: @escaping (CauseID) -> Void) {
    self.cause = cause
    self.onSave = onSave
    _name = State(initialValue: cause?.name ?? "")
  }

  var body: some View {
    NavigationStack {
      Form {
        Section {
          TextField("Name", text: $name)
            .textInputAutocapitalization(.words)
            .submitLabel(.done)
            .focused($isFocused)
            .onSubmit(save)
        } footer: {
          if isTaken {
            Text("A cause already has this name. If you removed it, you can add it again.")
          }
        }
      }
      .navigationTitle(cause == nil ? "New Cause" : "Rename Cause")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save", action: save)
            .disabled(isBlank || isTaken)
        }
      }
    }
    .presentationDetents([.medium])
    .onAppear { isFocused = true }
    .saveFailureAlert(isPresented: $saveFailed)
  }

  private var isBlank: Bool {
    name.allSatisfy(\.isWhitespace)
  }

  private var isTaken: Bool {
    guard let cause, !isBlank, var log = store.log else { return false }
    return !log.renameCause(cause.id, to: name)
  }

  private func save() {
    guard !isBlank, !isTaken else { return }
    do {
      let saved = try store.change { log in
        guard let cause else { return log.addCause(named: name) }
        return log.renameCause(cause.id, to: name) ? cause.id : nil
      }
      if let saved { onSave(saved) }
      dismiss()
    } catch {
      saveFailed = true
    }
  }
}
