import AppKit

@MainActor
enum DockIcon {
  static let shownKey = "showsDockIcon"

  static var isShown: Bool { UserDefaults.standard.bool(forKey: shownKey) }

  static func show(_ shown: Bool) {
    UserDefaults.standard.set(shown, forKey: shownKey)
    update()
  }

  static func followWindows() {
    update()
    _ = NotificationCenter.default.addObserver(
      forName: NSWindow.didChangeOcclusionStateNotification, object: nil, queue: .main
    ) { _ in
      MainActor.assumeIsolated { update() }
    }
  }

  private static func update() {
    let hasWindow = NSApp.windows.contains {
      $0.isVisible && $0.styleMask.contains(.titled) && !($0 is NSPanel)
    }
    let policy: NSApplication.ActivationPolicy = isShown || hasWindow ? .regular : .accessory
    if NSApp.activationPolicy() != policy { NSApp.setActivationPolicy(policy) }
  }
}
