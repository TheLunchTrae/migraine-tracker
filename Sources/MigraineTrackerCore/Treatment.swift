import Foundation

/// A medication taken on a day rather than for a migraine, such as a monthly injection.
public struct Treatment: Identifiable, Codable, Equatable, Sendable {
  public let id: UUID
  public let medicationID: ItemID
  public let day: CalendarDay
  public var amount: DoseAmount?

  init(id: UUID = UUID(), medicationID: ItemID, day: CalendarDay, amount: DoseAmount? = nil) {
    self.id = id
    self.medicationID = medicationID
    self.day = day
    self.amount = amount
  }
}
