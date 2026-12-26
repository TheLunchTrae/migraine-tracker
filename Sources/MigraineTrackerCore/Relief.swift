/// What people answered about how doses went. An answer nobody gave is nil, not zero, and each
/// answer says how many doses it rests on.
public struct Relief: Equatable, Sendable {
  public struct Helped: Equatable, Sendable {
    public let helpedCount: Int
    /// The doses with a yes or no answer.
    public let doseCount: Int

    /// From 0 to 1.
    public var share: Double { Double(helpedCount) / Double(doseCount) }
  }

  /// Averages over the doses that helped, with pain rated both before and after.
  public struct Pain: Equatable, Sendable {
    public let before: Double
    public let after: Double
    public let doseCount: Int

    /// Negative when there was less pain after the dose.
    public var change: Double { after - before }
  }

  public struct TimeToRelief: Equatable, Sendable {
    /// The median, so that one very long time doesn't change it much.
    public let typicalMinutes: Int
    public let doseCount: Int
  }

  public let helped: Helped?
  public let pain: Pain?
  public let timeToRelief: TimeToRelief?

  public var isEmpty: Bool { helped == nil && pain == nil && timeToRelief == nil }

  init(_ doses: [Dose]) {
    let answers = doses.compactMap(\.helped)
    helped =
      answers.isEmpty
      ? nil : Helped(helpedCount: answers.count { $0 }, doseCount: answers.count)

    let ratings = doses.compactMap { dose -> (before: Int, after: Int)? in
      guard dose.helped == true, let before = dose.painBefore, let after = dose.painAfter else {
        return nil
      }
      return (before, after)
    }
    pain =
      ratings.isEmpty
      ? nil
      : Pain(
        before: Double(ratings.map(\.before).reduce(0, +)) / Double(ratings.count),
        after: Double(ratings.map(\.after).reduce(0, +)) / Double(ratings.count),
        doseCount: ratings.count)

    let times = doses.compactMap(\.minutesToRelief).sorted()
    timeToRelief =
      times.isEmpty
      ? nil : TimeToRelief(typicalMinutes: Self.median(ofSorted: times), doseCount: times.count)
  }

  private static func median(ofSorted values: [Int]) -> Int {
    let middlePair = values[(values.count - 1) / 2] + values[values.count / 2]
    return Int((Double(middlePair) / 2).rounded())
  }
}
