import AppIntents
import Foundation
import MigraineTrackerCore

struct LogMedicationIntent: AppIntent {
  static let title: LocalizedStringResource = "Log Medication"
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
      medication.item, dose: medication.amount, amount: amount, unit: unit?.doseUnit, time: time,
      now: .now, timeZone: .current)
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
  let item: SpokenItem
  let amount: SpokenAmount?
  let time: Date
  private let now: Date
  private let timeZone: TimeZone

  /// The `dose` is part of the medication that was chosen. The amount and unit are set separately.
  init(
    _ item: SpokenItem, dose: SpokenAmount? = nil, amount: Double? = nil,
    unit: DoseAmount.Unit? = nil, time: Date? = nil, now: Date, timeZone: TimeZone
  ) throws(SiriFailure) {
    self.item = item
    if let amount {
      if dose != nil, unit == nil { throw .amountNeedsUnit }
      let isCountOfDose = unit == .tablets && dose?.unit != .tablets
      self.amount =
        if let dose, isCountOfDose {
          SpokenAmount(amount * dose.number, unit: dose.unit)
        } else {
          SpokenAmount(amount, unit: unit)
        }
    } else {
      self.amount = dose
    }
    self.time = time ?? now
    self.now = now
    self.timeZone = timeZone
    if amount != nil, self.amount == nil { throw .amountNotAboveZero }
  }

  /// Returns what Siri says was saved.
  @MainActor
  func log(in store: MigraineStore) throws -> String {
    let entry = SpokenEntry(
      loggedAt: now, timeZone: timeZone, kind: .medication(item, amount: amount, time: time))
    switch try store.addFromSiri(entry) {
    case .added(.dose(let dose, _)):
      return reply(
        id: dose.id, medicationID: dose.medicationID, saved: dose.amount,
        place: "with your migraine \(moment)", log: store.log)
    case .added(.treatment(let treatment)):
      return reply(
        id: treatment.id, medicationID: treatment.medicationID, saved: treatment.amount,
        place: "for \(day)", log: store.log)
    case .waiting:
      return waitingReply(asksAboutName: store.problems.contains { $0.id == entry.id })
    case .added(.migraine), .added(.endedMigraine), .noMigraineToEnd:
      throw SiriFailure.notSaved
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
      "Saved \(what), \(moment).",
      asksAboutName
        ? "It isn’t logged yet. The app will ask about “\(item.name)” when you open it."
        : SiriReplies.waiting,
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
    SiriReplies.moment(time, in: timeZone, now: now)
  }
}

extension SpokenAmount {
  /// Such as "50 mg" or "2 tablets".
  var text: String {
    unit.map { DoseAmount(strength: number, unit: $0).text } ?? number.formatted()
  }

  /// The way it's said, such as "50 milligrams".
  var spelledOutText: String {
    guard unit == .milligrams else { return text }
    return number == 1 ? "1 milligram" : "\(number.formatted()) milligrams"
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
