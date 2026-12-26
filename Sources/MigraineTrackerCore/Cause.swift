import Foundation

/// Identifies a cause in saved migraines, so a cause can be renamed without losing its history.
public struct CauseID: RawRepresentable, Hashable, Codable, Sendable {
  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }
}

public struct Cause: Identifiable, Hashable, Sendable {
  public let id: CauseID
  public let name: String
}

/// The raw values are saved in people's logs, so they can't change. The names can.
public enum CommonCause: String, CaseIterable, Sendable {
  case alcohol
  case brightLight = "bright-light"
  case caffeine
  case dehydration
  case exercise
  case food
  case hormones
  case loudNoise = "loud-noise"
  case oversleeping
  case poorSleep = "poor-sleep"
  case screenTime = "screen-time"
  case skippedMeal = "skipped-meal"
  case stress
  case strongSmell = "strong-smell"
  case travel
  case weather

  public var id: CauseID { CauseID(rawValue: rawValue) }

  public var name: String {
    switch self {
    case .alcohol: "Alcohol"
    case .brightLight: "Bright Light"
    case .caffeine: "Caffeine"
    case .dehydration: "Dehydration"
    case .exercise: "Exercise"
    case .food: "Food"
    case .hormones: "Hormonal Changes"
    case .loudNoise: "Loud Noise"
    case .oversleeping: "Oversleeping"
    case .poorSleep: "Poor Sleep"
    case .screenTime: "Screen Time"
    case .skippedMeal: "Skipped Meal"
    case .stress: "Stress"
    case .strongSmell: "Strong Smell"
    case .travel: "Travel"
    case .weather: "Weather Change"
    }
  }

  var cause: Cause { Cause(id: id, name: name) }
}

struct CustomCause: Codable, Equatable, Sendable {
  let id: CauseID
  var name: String
  var isHidden = false

  var cause: Cause { Cause(id: id, name: name) }
}
