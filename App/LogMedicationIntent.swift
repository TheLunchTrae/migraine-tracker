import AppIntents
import Foundation
import MigraineTrackerCore

struct LogMedicationIntent: AppIntent {
  static let title: LocalizedStringResource = "Log a Medication"
  static let description: IntentDescription? = IntentDescription(
    "Adds a medication to the migraine you have, or to the day you took it.")
  static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

  @Parameter(title: "Medication", requestValueDialog: "Which medication did you take?")
  var medication: MedicationEntity

  @Parameter(title: "Amount")
  var amount: Double?

  @Parameter(title: "Unit")
  var unit: MedicationUnit?

  @Parameter(title: "Time")
  var time: Date?

  @Dependency var store: MigraineStore

  static var parameterSummary: some ParameterSummary {
    Summary("Log \(\.$medication)") {
      \.$amount
      \.$unit
      \.$time
    }
  }

  @MainActor
  func perform() async throws -> some IntentResult & ProvidesDialog {
    let taken = try SpokenMedication(
      medication.item, amount: amount, unit: unit?.doseUnit, time: time, now: .now,
      timeZone: .current)
    let reply = try taken.log(in: store)
    return .result(dialog: "\(reply)")
  }
}

/// Shortcuts save the raw values, so they can't change.
enum MedicationUnit: String, AppEnum {
  case milligrams = "mg"
  case units
  case tablets

  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Unit"
  static let caseDisplayRepresentations: [MedicationUnit: DisplayRepresentation] = [
    .milligrams: DisplayRepresentation(title: "mg"),
    .units: DisplayRepresentation(title: "Units"),
    .tablets: DisplayRepresentation(title: "Tablets"),
  ]

  var doseUnit: DoseAmount.Unit {
    switch self {
    case .milligrams: .milligrams
    case .units: .units
    case .tablets: .tablets
    }
  }
}

/// A medication someone told Siri they took.
struct SpokenMedication {
  enum Failure: Error, CustomLocalizedStringResourceConvertible {
    case amountIsNotAboveZero
    case timeIsInTheFuture
    case notSaved

    var localizedStringResource: LocalizedStringResource {
      switch self {
      case .amountIsNotAboveZero: "The amount has to be more than zero. Nothing was logged."
      case .timeIsInTheFuture: "That time is in the future. Nothing was logged."
      case .notSaved: "Your medication couldn’t be saved. Nothing was logged."
      }
    }
  }

  let item: SpokenItem
  let amount: SpokenAmount?
  let time: Date
  private let now: Date
  private let timeZone: TimeZone

  init(
    _ item: SpokenItem, amount: Double? = nil, unit: DoseAmount.Unit? = nil, time: Date? = nil,
    now: Date, timeZone: TimeZone
  ) throws(Failure) {
    self.item = item
    self.amount = amount.flatMap { SpokenAmount($0, unit: unit) }
    self.time = time ?? now
    self.now = now
    self.timeZone = timeZone
    if amount != nil, self.amount == nil { throw .amountIsNotAboveZero }
    if self.time > now { throw .timeIsInTheFuture }
  }

  /// Returns what Siri says was saved.
  @MainActor
  func log(in store: MigraineStore) throws(Failure) -> String {
    let entry = SpokenEntry(
      loggedAt: now, timeZone: timeZone, kind: .medication(item, amount: amount, time: time))
    let outcome: MigraineStore.Outcome
    do {
      outcome = try store.add(entry)
    } catch {
      throw .notSaved
    }
    switch outcome {
    case .added(.dose(let dose, _)):
      return reply(
        id: dose.id, medicationID: dose.medicationID, saved: dose.amount,
        place: "with your migraine, \(moment)", log: store.log)
    case .added(.treatment(let treatment)):
      return reply(
        id: treatment.id, medicationID: treatment.medicationID, saved: treatment.amount,
        place: "for \(day)", log: store.log)
    case .waiting:
      return waitingReply(asksAboutName: store.problems.contains { $0.id == entry.id })
    case .added(.migraine), .added(.endedMigraine), .noMigraineToEnd:
      throw .notSaved
    }
  }

  private func reply(
    id: UUID, medicationID: ItemID, saved: DoseAmount?, place: String, log: MigraineLog?
  ) -> String {
    let name = log?.items([medicationID], in: .medication).first?.name ?? item.name
    let what = [name, saved?.text].compactMap(\.self).joined(separator: ", ")
    var sentences = ["Logged \(what), \(place)."]
    if saved == nil {
      sentences.append(
        amount == nil
          ? "No amount was recorded."
          : "The amount was left out because it had no unit.")
    } else if amount == nil {
      sentences.append("That’s the last amount you logged for it.")
    }
    if log?.hasLogged(medicationID, on: loggedDay, in: timeZone, besides: id) == true {
      sentences.append("It was already logged \(isToday ? "today" : "that day").")
    }
    return sentences.joined(separator: " ")
  }

  /// Only what was said, because the phone may be locked.
  private func waitingReply(asksAboutName: Bool) -> String {
    let what = [item.name, amount?.text].compactMap(\.self).joined(separator: ", ")
    var sentences = [
      "Kept \(what), \(moment).",
      asksAboutName
        ? "It isn’t logged yet. The app will ask about “\(item.name)” when you open it."
        : "Open the app to finish logging it.",
    ]
    if amount == nil {
      sentences.append("If you logged an amount for it before, the last one will be used.")
    }
    return sentences.joined(separator: " ")
  }

  private var loggedDay: CalendarDay { CalendarDay(time, in: timeZone) }

  private var isToday: Bool { loggedDay == CalendarDay(now, in: timeZone) }

  private var day: String {
    isToday
      ? "today"
      : time.formatted(Date.FormatStyle(date: .long, time: .omitted, timeZone: timeZone))
  }

  private var moment: String {
    let clockTime = time.formatted(
      Date.FormatStyle(date: .omitted, time: .shortened, timeZone: timeZone))
    return "\(day) at \(clockTime)"
  }
}

extension SpokenAmount {
  fileprivate var text: String {
    unit.map { DoseAmount(strength: number, unit: $0).text } ?? number.formatted()
  }
}

extension MigraineLog {
  fileprivate func hasLogged(
    _ medicationID: ItemID, on day: CalendarDay, in timeZone: TimeZone, besides id: UUID
  ) -> Bool {
    treatments(on: day).contains { $0.medicationID == medicationID && $0.id != id }
      || migraines.flatMap(\.doses).contains {
        $0.medicationID == medicationID && $0.id != id
          && CalendarDay($0.time, in: timeZone) == day
      }
  }
}
