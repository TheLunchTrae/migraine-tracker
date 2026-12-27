import MigraineTrackerCore
import SwiftUI

struct SettingsView: View {
  var testBuild = TestBuildIdentity(infoDictionary: Bundle.main.infoDictionary ?? [:])

  @Environment(MigraineStore.self) private var store
  @State private var saveFailed = false

  var body: some View {
    Form {
      if let log = store.log {
        Section {
          Picker("Medications to Show", selection: listsOnlyChosenMedications) {
            Text("All Medications").tag(false)
            Text("Only Ones I Choose").tag(true)
          }
          .pickerStyle(.inline)
          .labelsHidden()
          if log.listsOnlyChosenMedications {
            NavigationLink {
              MedicationChecklist()
            } label: {
              LabeledContent("Chosen Medications") {
                if log.chosenMedicationIDs.isEmpty {
                  Text("None")
                } else {
                  Text(log.chosenMedicationIDs.count, format: .number)
                }
              }
            }
          }
        } header: {
          Text("Medications to Show")
        } footer: {
          Text(
            "Medications you added are always shown. Migraines and treatments you already logged don’t change."
          )
        }
      }
      if let testBuild {
        Section("Test Build") {
          LabeledContent("Version", value: testBuild.versionAndBuild)
          Link(destination: testBuild.commitURL) {
            LabeledContent("Commit", value: testBuild.shortCommit)
          }
        }
      }
    }
    .navigationTitle("Settings")
    .toolbarTitleDisplayMode(
      ProcessInfo.processInfo.arguments.contains("-before") ? .automatic : .inlineLarge
    )
    .saveFailureAlert(isPresented: $saveFailed)
  }

  private var listsOnlyChosenMedications: Binding<Bool> {
    Binding {
      store.log?.listsOnlyChosenMedications ?? false
    } set: { onlyChosen in
      do {
        try store.change { $0.listsOnlyChosenMedications = onlyChosen }
      } catch {
        saveFailed = true
      }
    }
  }
}

struct MedicationChecklist: View {
  @Environment(MigraineStore.self) private var store
  @State private var search = ""
  @State private var saveFailed = false

  var body: some View {
    List {
      if let log = store.log {
        let groups = CommonMedication.Group.allCases.filter {
          !$0.items.matching(search).isEmpty
        }
        ForEach(groups, id: \.self) { group in
          Section(group.title) {
            ForEach(group.items.matching(search)) { item in
              ItemRow(
                item: item, search: search,
                isSelected: log.chosenMedicationIDs.contains(item.id)
              ) {
                toggle(item.id)
              }
            }
          }
        }
        if groups.isEmpty {
          Text("No matches.")
            .foregroundStyle(.secondary)
        }
      }
    }
    .navigationTitle("Chosen Medications")
    .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always))
    .autocorrectionDisabled()
    .saveFailureAlert(isPresented: $saveFailed)
  }

  private func toggle(_ id: ItemID) {
    do {
      try store.change { $0.chosenMedicationIDs.formSymmetricDifference([id]) }
    } catch {
      saveFailed = true
    }
  }
}
