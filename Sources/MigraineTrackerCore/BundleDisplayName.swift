import Foundation

extension Bundle {
  /// The name set once for the app and its widgets by the project's APP_DISPLAY_NAME build setting.
  public var displayName: String {
    object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? ""
  }
}
