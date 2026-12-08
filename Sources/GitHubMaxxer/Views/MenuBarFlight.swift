import AppKit
import SwiftUI

@MainActor
enum MenuBarFlight {
  static let duration = 1.1
  static let landing = 0.35
  private static var panel: NSPanel?

  static func destination(from origin: CGRect) -> CGRect? {
    guard
      let item = NSApp.windows.first(where: {
        $0.className == "NSStatusBarWindow" && $0.isVisible
      }),
      let itemScreen = item.screen,
      let screen = NSScreen.screens.first(where: { $0.frame.contains(CGPoint(x: origin.midX, y: origin.midY)) })
    else { return nil }
    return item.frame.offsetBy(
      dx: screen.frame.maxX - itemScreen.frame.maxX, dy: screen.frame.maxY - itemScreen.frame.maxY)
  }

  static func launch(_ content: some View, from origin: CGRect, to destination: CGRect) {
    let frame = origin.union(destination).insetBy(dx: -origin.width, dy: -origin.height)
    func center(_ rect: CGRect) -> CGPoint {
      CGPoint(x: rect.midX - frame.minX, y: frame.maxY - rect.midY)
    }
    let panel = NSPanel.overlay(frame: frame, level: .screenSaver)
    panel.ignoresMouseEvents = true
    panel.contentView = NSHostingView(
      rootView: Flight(
        content: content, start: center(origin), end: center(destination),
        scale: destination.height / origin.height
      )
      .frame(width: frame.width, height: frame.height))
    self.panel?.orderOut(nil)
    panel.orderFrontRegardless()
    self.panel = panel
    Task {
      try? await Task.sleep(for: .seconds(duration + landing))
      guard self.panel === panel else { return }
      panel.orderOut(nil)
      self.panel = nil
    }
  }
}

struct ScreenAnchor: NSViewRepresentable {
  @MainActor final class Reference {
    fileprivate weak var view: NSView?

    var frame: CGRect? {
      view.flatMap { view in view.window?.convertToScreen(view.convert(view.bounds, to: nil)) }
    }
  }

  let reference: Reference

  func makeNSView(context: Context) -> NSView {
    let view = NSView()
    reference.view = view
    return view
  }

  func updateNSView(_ view: NSView, context: Context) {}
}

private struct Flight<Content: View>: View {
  let content: Content
  let start: CGPoint
  let end: CGPoint
  let scale: Double
  @State private var progress = 0.0
  @State private var landed = false

  var body: some View {
    content
      .scaleEffect(landed ? 1.6 : 1)
      .opacity(landed ? 0 : 1)
      .modifier(Trajectory(progress: progress, start: start, end: end, scale: scale))
      .task {
        withAnimation(.timingCurve(0.45, 0, 0.2, 1, duration: MenuBarFlight.duration)) {
          progress = 1
        } completion: {
          withAnimation(.easeOut(duration: MenuBarFlight.landing)) { landed = true }
        }
      }
  }
}

private struct Trajectory: ViewModifier, Animatable {
  var progress: Double
  let start: CGPoint
  let end: CGPoint
  let scale: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let t = progress
    let lift = sin(.pi * t)
    let control = CGPoint(x: start.x, y: end.y)
    let position = CGPoint(
      x: (1 - t) * (1 - t) * start.x + 2 * (1 - t) * t * control.x + t * t * end.x,
      y: (1 - t) * (1 - t) * start.y + 2 * (1 - t) * t * control.y + t * t * end.y)
    content
      .scaleEffect((1 + (scale - 1) * t) * (1 + 0.3 * lift))
      .rotationEffect(.degrees(-14 * lift))
      .shadow(color: .black.opacity(0.25 * lift), radius: 12 * lift, y: 6 * lift)
      .position(position)
  }
}
