import MigraineTrackerCore
import SwiftUI

struct CausePicker: View {
  @Binding var selection: Set<ItemID>

  var body: some View {
    ItemPicker(kind: .cause, inUse: selection) {
      selection.formSymmetricDifference([$0])
    } onAdd: {
      selection.insert($0)
    }
  }
}

/// Closes once a medication is chosen.
struct MedicationPicker: View {
  let inUse: Set<ItemID>
  let onChoose: (ItemID) -> Void

  @Environment(\.dismiss) private var dismiss

  var body: some View {
    ItemPicker(kind: .medication, inUse: inUse, onTap: choose, onAdd: choose)
  }

  private func choose(_ id: ItemID) {
    onChoose(id)
    dismiss()
  }
}

/// Logs the medication chosen for a day, without a migraine.
struct TreatmentPicker: View {
  let day: CalendarDay

  @Environment(MigraineStore.self) private var store
  @Environment(\.dismiss) private var dismiss
  @State private var saveFailed = false

  var body: some View {
    NavigationStack {
      ItemPicker(
        kind: .medication, inUse: [],
        medicationGroups: [.preventive, .triptan, .analgesic, .otherAcute],
        onTap: log, onAdd: log
      )
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(role: .close) { dismiss() }
        }
      }
    }
    .saveFailureAlert(isPresented: $saveFailed)
  }

  private func log(_ id: ItemID) {
    do {
      try store.change { $0.logTreatment(id, on: day) }
      dismiss()
    } catch {
      saveFailed = true
    }
  }
}

private struct ItemPicker: View {
  let kind: ItemKind
  /// The items the migraine being edited has. They can't be removed until it no longer does.
  let inUse: Set<ItemID>
  var medicationGroups = CommonMedication.Group.allCases
  let onTap: (ItemID) -> Void
  let onAdd: (ItemID) -> Void

  @Environment(MigraineStore.self) private var store
  @State private var search = ""
  @State private var isAdding = false
  @State private var addedID: ItemID?
  @State private var renamedItem: Item?
  @State private var saveFailed = false

  var body: some View {
    List {
      if let log = store.log {
        let customItems = log.customItems(kind, including: inUse).matching(search)
        let builtInSections = matchingBuiltInSections(log)
        if !isSearching || !customItems.isEmpty {
          Section(kind.customTitle) {
            ForEach(customItems) { item in
              row(item)
                .swipeActions {
                  if !inUse.contains(item.id) {
                    Button("Remove", role: .destructive) { remove(item) }
                  }
                  Button("Rename") { renamedItem = item }
                }
            }
            if !isSearching { addButton }
          }
        }
        if kind == .medication, !isSearching {
          medicationsToShow(log, isEmpty: builtInSections.isEmpty)
        }
        ForEach(builtInSections) { section in
          Section(section.title) {
            ForEach(section.items, content: row)
          }
        }
        if isSearching {
          Section {
            if customItems.isEmpty, builtInSections.isEmpty {
              Text("No matches.")
                .foregroundStyle(.secondary)
            }
            addButton
          }
        }
      }
    }
    .navigationTitle(kind.title)
    .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always))
    .autocorrectionDisabled()
    .sheet(isPresented: $isAdding, onDismiss: useAddedItem) {
      ItemNameForm(kind: kind, item: nil, suggestedName: search) { addedID = $0 }
    }
    .sheet(item: $renamedItem) { ItemNameForm(kind: kind, item: $0) { _ in } }
    .saveFailureAlert(isPresented: $saveFailed)
  }

  private var isSearching: Bool {
    !search.allSatisfy(\.isWhitespace)
  }

  private var addButton: some View {
    Button(kind.addTitle, systemImage: "plus") { isAdding = true }
  }

  private func matchingBuiltInSections(_ log: MigraineLog) -> [BuiltInSection] {
    let sections =
      switch kind {
      case .cause:
        [BuiltInSection(title: "Common Causes", items: kind.builtInItems.matching(search))]
      case .medication:
        medicationGroups.map {
          BuiltInSection(
            title: $0.title, items: log.medications(in: $0, including: inUse, matching: search))
        }
      }
    return sections.filter { !$0.items.isEmpty }
  }

  private func medicationsToShow(_ log: MigraineLog, isEmpty: Bool) -> some View {
    Section {
      NavigationLink("Choose Medications to Show") { SettingsView() }
    } footer: {
      Text(medicationsToShowHint(log, isEmpty: isEmpty))
    }
  }

  private func medicationsToShowHint(_ log: MigraineLog, isEmpty: Bool) -> String {
    if !log.listsOnlyChosenMedications {
      "You can shorten this list to the medications you take."
    } else if isEmpty {
      "You haven’t chosen any yet. You can still search for any medication."
    } else {
      "Search to find medications that aren’t shown."
    }
  }

  private func row(_ item: Item) -> some View {
    ItemRow(
      item: item, search: search, isSelected: kind == .cause && inUse.contains(item.id)
    ) {
      onTap(item.id)
    }
  }

  private func useAddedItem() {
    if let addedID {
      search = ""
      onAdd(addedID)
    }
    addedID = nil
  }

  private func remove(_ item: Item) {
    do {
      try store.change { $0.removeItem(item.id, from: kind) }
    } catch {
      saveFailed = true
    }
  }
}

struct ItemRow: View {
  let item: Item
  let search: String
  let isSelected: Bool
  let onTap: () -> Void

  var body: some View {
    Button(action: onTap) {
      HStack {
        VStack(alignment: .leading) {
          Text(item.name)
          if let matchedBrandName = item.brandName(matching: search) {
            Text(matchedBrandName)
              .font(.subheadline)
              .foregroundStyle(.secondary)
          }
        }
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
}

private struct BuiltInSection: Identifiable {
  let title: String
  let items: [Item]

  var id: String { title }
}

private struct ItemNameForm: View {
  let kind: ItemKind
  let item: Item?
  let onSave: (ItemID) -> Void

  @Environment(MigraineStore.self) private var store
  @Environment(\.dismiss) private var dismiss
  @FocusState private var isFocused: Bool
  @State private var name: String
  @State private var saveFailed = false

  init(
    kind: ItemKind, item: Item?, suggestedName: String = "", onSave: @escaping (ItemID) -> Void
  ) {
    self.kind = kind
    self.item = item
    self.onSave = onSave
    _name = State(initialValue: item?.name ?? suggestedName)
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
            Text(kind.nameTakenMessage)
          }
        }
      }
      .navigationTitle(item == nil ? kind.addTitle : kind.renameTitle)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(role: .cancel) { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save", systemImage: "checkmark", role: .confirm, action: save)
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
    guard let item, !isBlank, var log = store.log else { return false }
    return !log.renameItem(item.id, to: name, in: kind)
  }

  private func save() {
    guard !isBlank, !isTaken else { return }
    do {
      let saved = try store.change { log in
        guard let item else { return log.addItem(named: name, to: kind) }
        return log.renameItem(item.id, to: name, in: kind) ? item.id : nil
      }
      if let saved { onSave(saved) }
      dismiss()
    } catch {
      saveFailed = true
    }
  }
}

extension CommonMedication.Group {
  var title: String {
    switch self {
    case .triptan: "Triptans"
    case .analgesic: "Pain Relievers"
    case .otherAcute: "Other Migraine Medicines"
    case .preventive: "Preventives"
    }
  }
}

extension ItemKind {
  fileprivate var title: String {
    switch self {
    case .cause: "Causes"
    case .medication: "Medication"
    }
  }

  fileprivate var customTitle: String {
    switch self {
    case .cause: "Your Causes"
    case .medication: "Your Medications"
    }
  }

  fileprivate var addTitle: String {
    switch self {
    case .cause: "Add Cause"
    case .medication: "Add Medication"
    }
  }

  fileprivate var renameTitle: String {
    switch self {
    case .cause: "Rename Cause"
    case .medication: "Rename Medication"
    }
  }

  fileprivate var nameTakenMessage: String {
    switch self {
    case .cause:
      "A cause already has this name. If you removed it, you can add it again."
    case .medication:
      "A medication already has this name. If you removed it, you can add it again."
    }
  }
}
