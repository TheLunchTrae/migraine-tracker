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
    case analgesic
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

  /// U.S. brands, for search only, including some no longer sold. Each has exactly this medication's
  /// ingredients, so brands that add another are left out, and Excedrin, which is sold in several
  /// formulas, is listed by product. Botox is part of its medication's name.
  var brandNames: [String] {
    switch self {
    case .acetaminophen: ["Tylenol", "Panadol"]
    case .acetaminophenAspirinCaffeine: ["Excedrin Migraine", "Excedrin Extra Strength"]
    case .almotriptan: ["Axert"]
    case .amitriptyline: ["Elavil", "Endep"]
    case .aspirin: ["Bayer Aspirin", "Bufferin", "Ecotrin", "Vazalore"]
    case .atenolol: ["Tenormin"]
    case .atogepant: ["Qulipta"]
    case .candesartan: ["Atacand"]
    case .celecoxib: ["Celebrex", "Elyxyb"]
    case .diclofenac: ["Cambia", "Cataflam", "Voltaren", "Voltaren XR", "Zipsor", "Zorvolex"]
    case .dihydroergotamine: ["Atzumi", "Brekiya", "D.H.E. 45", "DHE-45", "Migranal", "Trudhesa"]
    case .divalproex: ["Depakote", "Depakote ER", "Depakote Sprinkle"]
    case .eletriptan: ["Relpax"]
    case .eptinezumab: ["Vyepti"]
    case .erenumab: ["Aimovig"]
    case .fremanezumab: ["Ajovy"]
    case .frovatriptan: ["Frova"]
    case .galcanezumab: ["Emgality"]
    case .ibuprofen: ["Advil", "Advil Migraine", "Motrin", "Motrin IB"]
    case .lasmiditan: ["Reyvow"]
    case .metoprolol: ["Kapspargo Sprinkle", "Lopressor", "Toprol-XL", "Toprol XL"]
    case .nadolol: ["Corgard"]
    case .naproxen: ["Aleve", "Anaprox", "Anaprox DS", "Naprelan", "Naprosyn", "EC-Naprosyn"]
    case .naratriptan: ["Amerge"]
    case .onabotulinumtoxinA: []
    case .propranolol: ["Inderal", "Inderal LA", "Inderal XL", "InnoPran XL"]
    case .rimegepant: ["Nurtec ODT"]
    case .rizatriptan: ["Maxalt", "Maxalt-MLT", "RizaFilm"]
    case .sumatriptan:
      [
        "Imitrex", "Alsuma", "Onzetra Xsail", "Sumavel DosePro", "Tosymra", "Zecuity",
        "Zembrace SymTouch",
      ]
    case .timolol: ["Blocadren"]
    case .topiramate: ["Topamax", "Eprontia", "Qudexy XR", "Trokendi XR"]
    case .ubrogepant: ["Ubrelvy"]
    case .valproate: ["Depacon", "Depakene"]
    case .venlafaxine: ["Effexor", "Effexor XR"]
    case .zavegepant: ["Zavzpret"]
    case .zolmitriptan: ["Zomig", "Zomig-ZMT"]
    }
  }

  /// Rimegepant is taken both to treat a migraine and to prevent them.
  public var groups: Set<Group> {
    switch self {
    case .almotriptan, .eletriptan, .frovatriptan, .naratriptan, .rizatriptan, .sumatriptan,
      .zolmitriptan:
      [.triptan]
    case .acetaminophen, .acetaminophenAspirinCaffeine, .aspirin, .celecoxib, .diclofenac,
      .ibuprofen, .naproxen:
      [.analgesic]
    case .dihydroergotamine, .lasmiditan, .ubrogepant, .zavegepant:
      [.otherAcute]
    case .rimegepant:
      [.otherAcute, .preventive]
    case .amitriptyline, .atenolol, .atogepant, .candesartan, .divalproex, .eptinezumab, .erenumab,
      .fremanezumab, .galcanezumab, .metoprolol, .nadolol, .onabotulinumtoxinA, .propranolol,
      .timolol, .topiramate, .valproate, .venlafaxine:
      [.preventive]
    }
  }

  /// The strengths sold in the U.S., across tablets, sprays and injections, except the usual dose
  /// for onabotulinumtoxinA. Empty for valproate, whose strengths weren't confirmed on a label.
  public var strengths: [Double] {
    switch self {
    case .acetaminophen: [325, 500, 650]
    case .acetaminophenAspirinCaffeine: [1]
    case .almotriptan: [6.25, 12.5]
    case .amitriptyline: [10, 25, 50, 75, 100, 150]
    case .aspirin: [81, 325, 500]
    case .atenolol: [25, 50, 100]
    case .atogepant: [10, 30, 60]
    case .candesartan: [4, 8, 16, 32]
    case .celecoxib: [50, 100, 120, 200, 400]
    case .diclofenac: [25, 50, 75, 100]
    case .dihydroergotamine: [0.5, 0.725, 1, 5.2]
    case .divalproex: [125, 250, 500]
    case .eletriptan: [20, 40]
    case .eptinezumab: [100, 300]
    case .erenumab: [70, 140]
    case .fremanezumab: [225]
    case .frovatriptan: [2.5]
    case .galcanezumab: [120]
    case .ibuprofen: [200, 300, 400, 600, 800]
    case .lasmiditan: [50, 100]
    case .metoprolol: [25, 37.5, 50, 75, 100, 200]
    case .nadolol: [20, 40, 80]
    case .naproxen: [220, 250, 275, 375, 500, 550]
    case .naratriptan: [1, 2.5]
    case .onabotulinumtoxinA: [155]
    case .propranolol: [10, 20, 40, 60, 80, 120, 160]
    case .rimegepant: [75]
    case .rizatriptan: [5, 10]
    case .sumatriptan: [3, 4, 5, 6, 10, 11, 20, 25, 50, 100]
    case .timolol: [5, 10, 20]
    case .topiramate: [15, 25, 50, 100, 150, 200]
    case .ubrogepant: [50, 100]
    case .valproate: []
    case .venlafaxine: [25, 37.5, 50, 75, 100, 150, 225]
    case .zavegepant: [10]
    case .zolmitriptan: [2.5, 5]
    }
  }

  public var unit: DoseAmount.Unit {
    switch self {
    case .acetaminophenAspirinCaffeine: .tablets
    case .onabotulinumtoxinA: .units
    default: .milligrams
    }
  }

  var item: Item { Item(id: id, name: name, brandNames: brandNames) }
}
