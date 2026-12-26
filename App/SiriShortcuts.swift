import AppIntents

struct SiriShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: LogMigraineIntent(),
      phrases: [
        "Log a migraine in \(.applicationName)",
        "Log my migraine in \(.applicationName)",
        "Start a migraine in \(.applicationName)",
        "Log a migraine with pain \(\.$painLevel) in \(.applicationName)",
        "Log a pain \(\.$painLevel) migraine in \(.applicationName)",
      ],
      shortTitle: "Log Migraine",
      systemImageName: "brain.head.profile")
    AppShortcut(
      intent: EndMigraineIntent(),
      phrases: [
        "End my migraine in \(.applicationName)",
        "End a migraine in \(.applicationName)",
        "My migraine ended in \(.applicationName)",
      ],
      shortTitle: "End Migraine",
      systemImageName: "checkmark")
    AppShortcut(
      intent: LogMedicationIntent(),
      phrases: [
        "Log \(\.$medication) in \(.applicationName)",
        "Log a medication in \(.applicationName)",
      ],
      shortTitle: "Log Medication",
      systemImageName: "pills")
  }
}
