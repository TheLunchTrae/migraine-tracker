import MigraineTrackerCore
import SwiftUI

extension View {
  /// Asks about something said to Siri that couldn't be logged without an answer.
  func siriProblemAlert(
    _ problem: Binding<SpokenEntry.Problem?>, saveFailed: Binding<Bool>
  ) -> some View {
    modifier(SiriProblemAlert(problem: problem, saveFailed: saveFailed))
  }
}

private struct SiriProblemAlert: ViewModifier {
  @Binding var problem: SpokenEntry.Problem?
  @Binding var saveFailed: Bool

  @Environment(MigraineStore.self) private var store

  func body(content: Content) -> some View {
    content.alert(
      Text(problem.map { title($0) } ?? ""), isPresented: isPresented, presenting: problem
    ) {
      actions($0)
    } message: {
      Text(message($0))
    }
  }

  private var isPresented: Binding<Bool> {
    Binding {
      problem != nil
    } set: { isPresented in
      if !isPresented { problem = nil }
    }
  }

  @ViewBuilder
  private func actions(_ problem: SpokenEntry.Problem) -> some View {
    switch problem.reason {
    case .unknownName:
      Button("Add") { answer { try store.addItem(for: problem) } }
      Button("Don’t Add", role: .cancel) { answer { try store.leaveOut(problem) } }
    case .severalMatches(_, _, let items):
      ForEach(items) { item in
        Button(item.name) { answer { try store.useItem(item.id, for: problem) } }
      }
      Button("Don’t Add", role: .cancel) { answer { try store.leaveOut(problem) } }
    case .noMigraineToEnd:
      Button("OK", role: .cancel) { answer { try store.leaveOut(problem) } }
    }
  }

  private func answer(_ save: () throws -> Void) {
    do {
      try save()
    } catch {
      saveFailed = true
    }
  }

  private func title(_ problem: SpokenEntry.Problem) -> String {
    switch problem.reason {
    case .unknownName(let item, .cause): "Add “\(item.name)” to Your Causes?"
    case .unknownName(let item, .medication): "Add “\(item.name)” to Your Medications?"
    case .severalMatches(let item, _, _): "Which “\(item.name)” Did You Mean?"
    case .noMigraineToEnd: "No Migraine to End"
    }
  }

  private func message(_ problem: SpokenEntry.Problem) -> String {
    let entry = problem.entry
    let time = entry.time.formatted(
      Date.FormatStyle(date: .abbreviated, time: .shortened, timeZone: entry.timeZone))
    return switch problem.reason {
    case .unknownName(_, .cause), .severalMatches(_, .cause, _):
      "You told Siri this caused your migraine on \(time). If you don’t add it, the migraine is logged without it."
    case .unknownName(_, .medication), .severalMatches(_, .medication, _):
      "You told Siri you took this on \(time). If you don’t add it, it isn’t logged."
    case .noMigraineToEnd:
      "You told Siri your migraine ended on \(time), but none was going then. Nothing was changed."
    }
  }
}
