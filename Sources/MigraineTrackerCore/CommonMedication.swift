import Foundation

/// The raw values are saved in people's logs, so they can't change. The names can.
public enum CommonMedication: String, CaseIterable, Sendable {
  case acetaminophen
  case acetaminophenAspirinCaffeine = "acetaminophen-aspirin-caffeine"
  case almotriptan
  case amitriptyline
  case aspirin
  case atenolol
  case atogepant
  case candesartan
  case celecoxib
  case diclofenac
  case dihydroergotamine
  case divalproex
  case eletriptan
  case eptinezumab
  case erenumab
  case fremanezumab
  case frovatriptan
  case galcanezumab
  case ibuprofen
  case lasmiditan
  case metoprolol
  case nadolol
  case naproxen
  case naratriptan
  case onabotulinumtoxinA = "onabotulinumtoxin-a"
  case propranolol
  case rimegepant
  case rizatriptan
  case sumatriptan
  case timolol
  case topiramate
  case ubrogepant
  case valproate
  case venlafaxine
  case zavegepant
  case zolmitriptan

  public enum Group: CaseIterable, Sendable {
    case triptan
    case otherAcute
    case preventive

    public var items: [Item] {
      CommonMedication.allCases.filter { $0.groups.contains(self) }.map(\.item)
    }
  }

  public var id: ItemID { ItemID(rawValue: rawValue) }

  public var name: String {
    switch self {
    case .acetaminophenAspirinCaffeine: "Acetaminophen, Aspirin and Caffeine"
    case .onabotulinumtoxinA: "OnabotulinumtoxinA (Botox)"
    default: rawValue.capitalized
    }
  }

  /// Rimegepant is taken both to treat a migraine and to prevent them.
  public var groups: Set<Group> {
    switch self {
    case .almotriptan, .eletriptan, .frovatriptan, .naratriptan, .rizatriptan, .sumatriptan,
      .zolmitriptan:
      [.triptan]
    case .acetaminophen, .acetaminophenAspirinCaffeine, .aspirin, .celecoxib, .diclofenac,
      .dihydroergotamine, .ibuprofen, .lasmiditan, .naproxen, .ubrogepant, .zavegepant:
      [.otherAcute]
    case .rimegepant:
      [.otherAcute, .preventive]
    case .amitriptyline, .atenolol, .atogepant, .candesartan, .divalproex, .eptinezumab, .erenumab,
      .fremanezumab, .galcanezumab, .metoprolol, .nadolol, .onabotulinumtoxinA, .propranolol,
      .timolol, .topiramate, .valproate, .venlafaxine:
      [.preventive]
    }
  }

  var item: Item { Item(id: id, name: name) }
}
