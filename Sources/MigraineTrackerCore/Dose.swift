import Foundation

public struct Dose: Identifiable, Codable, Equatable, Sendable {
  public let id: UUID
  public let medicationID: ItemID
  public var time: Date
  /// Nil until someone says whether it helped.
  public var helped: Bool?
  public var amount: DoseAmount?

  public init(medicationID: ItemID, time: Date, helped: Bool? = nil, amount: DoseAmount? = nil) {
    id = UUID()
    self.medicationID = medicationID
    self.time = time
    self.helped = helped
    self.amount = amount
  }
}
