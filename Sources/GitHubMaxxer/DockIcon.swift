import AppKit

@MainActor
enum DockIcon {
  static let shownKey = "showsDockIcon"

  static var isShown: Bool { UserDefaults.standard.bool(forKey: shownKey) }

  static func show(_ shown: Bool) {
    UserDefaults.standard.set(shown, forKey: shownKey)
    apply()
    NSApplication.shared.activate()
  }

  static func apply() {
    NSApplication.shared.setActivationPolicy(isShown ? .regular : .accessory)
  }
}
