import AppKit
import SwiftUI

extension NSPanel {
  public static func overlay(frame: CGRect, level: NSWindow.Level) -> NSPanel {
    let panel = NSPanel(
      contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
      defer: false)
    panel.level = level
    panel.collectionBehavior = [
      .canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle,
    ]
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = false
    panel.hidesOnDeactivate = false
    panel.canHide = false
    return panel
  }
}

public struct ScreenAnchor: NSViewRepresentable {
  @MainActor public final class Reference {
    fileprivate weak var view: NSView?

    public init() {}

    public var frame: CGRect? {
      view.flatMap { view in view.window?.convertToScreen(view.convert(view.bounds, to: nil)) }
    }

    public var screen: NSScreen? { view?.window?.screen }
  }

  let reference: Reference

  public init(reference: Reference) { self.reference = reference }

  public func makeNSView(context: Context) -> NSView {
    let view = NSView()
    reference.view = view
    return view
  }

  public func updateNSView(_ view: NSView, context: Context) {}
}
