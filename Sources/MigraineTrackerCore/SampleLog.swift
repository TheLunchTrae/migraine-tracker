import Foundation

extension MigraineLog {
  /// Made-up entries for previews, such as the widget gallery's.
  public static func sample(now: Date, timeZone: TimeZone) -> MigraineLog {
    let today = CalendarDay(now, in: timeZone)
    var log = MigraineLog()
    for index in 0..<75 {
      var migraine = Migraine(
        on: today.adding(-1 - index * 5, .day), now: now, timeZone: timeZone)
      migraine.causeIDs = Set(
        [
          index % 2 == 0 ? CommonCause.stress : nil, index % 3 == 0 ? .poorSleep : nil,
          index % 4 == 1 ? .weather : nil, index % 5 == 1 ? .skippedMeal : nil,
        ].compactMap { $0?.id })
      migraine.doses = [
        Dose(
          medicationID: CommonMedication.sumatriptan.id, time: migraine.start,
          helped: index % 4 != 1)
      ]
      if index % 3 == 1 {
        migraine.doses.append(
          Dose(
            medicationID: CommonMedication.ibuprofen.id, time: migraine.start,
            helped: index % 2 == 0))
      }
      log.save(migraine)
    }
    return log
  }
}
