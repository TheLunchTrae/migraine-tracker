import AppIntents
import MigraineTrackerCore

/// `Migraine.painLevels` as a fixed list, which a phrase for Siri can include and a number can't.
enum PainLevel: Int, AppEnum {
  case one = 1
  case two, three, four, five, six, seven, eight, nine, ten

  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Pain"
  static let caseDisplayRepresentations: [PainLevel: DisplayRepresentation] = [
    .one: DisplayRepresentation(title: "1", synonyms: ["one"]),
    .two: DisplayRepresentation(title: "2", synonyms: ["two"]),
    .three: DisplayRepresentation(title: "3", synonyms: ["three"]),
    .four: DisplayRepresentation(title: "4", synonyms: ["four"]),
    .five: DisplayRepresentation(title: "5", synonyms: ["five"]),
    .six: DisplayRepresentation(title: "6", synonyms: ["six"]),
    .seven: DisplayRepresentation(title: "7", synonyms: ["seven"]),
    .eight: DisplayRepresentation(title: "8", synonyms: ["eight"]),
    .nine: DisplayRepresentation(title: "9", synonyms: ["nine"]),
    .ten: DisplayRepresentation(title: "10", synonyms: ["ten"]),
  ]
}

struct LogMigraineIntent: AppIntent {
  static let title: LocalizedStringResource = "Log Migraine"
  static let description: IntentDescription? = IntentDescription(
    "Logs a migraine. It starts now unless you set a start, and is still going unless you set an end."
  )
  static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

  static var parameterSummary: some ParameterSummary {
    Summary("Log a migraine") {
      \.$start
      \.$end
      \.$painLevel
      \.$causes
    }
  }

  @Parameter(title: "Start")
  var start: Date?

  @Parameter(title: "End")
  var end: Date?

  @Parameter(title: "Pain")
  var painLevel: PainLevel?

  @Parameter(title: "Causes")
  var causes: [CauseEntity]?

  @Dependency var store: MigraineStore

  @MainActor
  func perform() async throws -> some IntentResult & ProvidesDialog {
    let reply = try store.logMigraine(
      start: start, end: end, painLevel: painLevel, causes: (causes ?? []).map(\.item))
    return .result(dialog: "\(reply)")
  }
}

struct EndMigraineIntent: AppIntent {
  static let title: LocalizedStringResource = "End Migraine"
  static let description: IntentDescription? = IntentDescription(
    "Ends the migraine that’s still going, now unless you set a time.")
  static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

  static var parameterSummary: some ParameterSummary {
    Summary("End my migraine") {
      \.$end
    }
  }

  @Parameter(title: "End")
  var end: Date?

  @Dependency var store: MigraineStore

  @MainActor
  func perform() async throws -> some IntentResult & ProvidesDialog {
    let reply = try store.endMigraine(at: end)
    return .result(dialog: "\(reply)")
  }
}

extension MigraineStore {
  /// Returns what Siri says.
  func logMigraine(
    start: Date? = nil, end: Date? = nil, painLevel: PainLevel? = nil, causes: [SpokenItem] = [],
    now: Date = .now, timeZone: TimeZone = .current
  ) throws -> String {
    if let end {
      guard end <= now else { throw SiriFailure.inFuture }
      guard let start else { throw SiriFailure.endWithoutStart }
      guard Migraine(start: start, end: end, timeZone: timeZone).hasValidTimes else {
        throw SiriFailure.endNotAfterStart
      }
    }
    let entry = SpokenEntry(
      loggedAt: now, timeZone: timeZone,
      kind: .migraine(start: start, end: end, painLevel: painLevel?.rawValue, causes: causes))

    guard case .added(.migraine(let migraine)) = try addFromSiri(entry), let log else {
      let said = Migraine(
        start: entry.time, end: end, timeZone: timeZone, painLevel: painLevel?.rawValue)
      let text = Self.describe(said, causes: causes.map(\.name), now: now)
      return "Saved \(text) \(SiriReplies.waiting)"
    }
    let causeNames = log.items(migraine.causeIDs, in: .cause).map(\.name)
    let reply = "Logged \(Self.describe(migraine, causes: causeNames, now: now))"
    let other = log.migraines.last { $0.id != migraine.id && $0.end == nil && $0.start <= now }
    guard let other else { return reply }
    let otherStart = SiriReplies.moment(other.start, in: other.timeZone, now: now)
    return "\(reply) You also have a migraine that started \(otherStart) and is still going."
  }

  /// Returns what Siri says.
  func endMigraine(
    at end: Date? = nil, now: Date = .now, timeZone: TimeZone = .current
  ) throws -> String {
    let end = end ?? now
    let entry = SpokenEntry(loggedAt: now, timeZone: timeZone, kind: .endMigraine(at: end))
    let ended = SiriReplies.moment(end, in: timeZone, now: now)
    switch try addFromSiri(entry) {
    case .added(.endedMigraine(let migraine)):
      let started = SiriReplies.moment(migraine.start, in: migraine.timeZone, now: now)
      return "Logged that the migraine that started \(started) ended \(ended)."
    case .noMigraineToEnd:
      return "No migraine that started before then is still going, so nothing was logged."
    case .added, .waiting:
      return "Saved that your migraine ended \(ended). \(SiriReplies.waiting)"
    }
  }

  private static func describe(_ migraine: Migraine, causes: [String], now: Date) -> String {
    let started = SiriReplies.moment(migraine.start, in: migraine.timeZone, now: now)
    var text = "a migraine that started \(started)"
    if let end = migraine.end {
      text += " and ended \(SiriReplies.moment(end, in: migraine.timeZone, now: now))."
    } else {
      text += " and is still going."
    }
    if let painLevel = migraine.painLevel {
      text += " Pain \(painLevel) of \(Migraine.painLevels.upperBound)."
    }
    if !causes.isEmpty {
      text += " \(causes.count == 1 ? "Cause" : "Causes"): \(causes.formatted(.list(type: .and)))."
    }
    return text
  }
}
