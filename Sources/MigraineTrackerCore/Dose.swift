import Foundation

public struct Dose: Identifiable, Codable, Equatable, Sendable {
  public let id: UUID
  public let medicationID: ItemID
  public var time: Date
  /// Nil until someone says whether it helped.
  public var helped: Bool?
  public var amount: DoseAmount?
  /// The pain when the dose was taken, from `Migraine.painLevels`. Nil when it wasn't rated.
  public var painBefore: Int?
  /// The pain after the dose, from `painLevelsAfter`. Nil when it wasn't rated, and 0 for no pain.
  /// Saved only for a dose that helped.
  public var painAfter: Int?
  /// From `reliefTimes`. Saved only for a dose that helped.
  public var minutesToRelief: Int?

  public static let painLevelsAfter = 0...Migraine.painLevels.upperBound
  /// The times to choose from, in minutes.
  public static let reliefTimes = [15, 30, 45, 60, 90, 120, 180, 240, 360, 480, 720, 1440]

  public init(
    id: UUID = UUID(), medicationID: ItemID, time: Date, helped: Bool? = nil,
    amount: DoseAmount? = nil,
    painBefore: Int? = nil, painAfter: Int? = nil, minutesToRelief: Int? = nil
  ) {
    self.id = id
    self.medicationID = medicationID
    self.time = time
    self.helped = helped
    self.amount = amount
    self.painBefore = painBefore
    self.painAfter = painAfter
    self.minutesToRelief = minutesToRelief
  }
}
