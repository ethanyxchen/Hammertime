import AppKit
import SwiftUI
import Testing

@testable import GitHubMaxxer

@MainActor
struct SettingsPaneTests {
  @Test func paneThatFitsHugsItsFormOutsideAnyScrollView() {
    let pane = host(rows: 3)
    #expect(pane.frame.height < SettingsPane.maxHeight)
    #expect(scrollViews(wrappingAnotherIn: pane).isEmpty)
  }

  @Test func tallPaneStopsAtTheMaximumHeightAndScrolls() {
    let pane = host(rows: 40)
    #expect(pane.frame.height == SettingsPane.maxHeight)
    let wrappers = scrollViews(wrappingAnotherIn: pane)
    #expect(wrappers.count == 1)
    #expect(wrappers.allSatisfy { ($0.documentView?.frame.height ?? 0) > $0.contentSize.height })
  }

  private func host(rows: Int) -> NSView {
    let controller = NSHostingController(
      rootView: Form {
        ForEach(0..<rows, id: \.self) { row in Toggle("Row \(row)", isOn: .constant(true)) }
      }
      .settingsPane()
      .frame(width: 540))
    controller.sizingOptions = .preferredContentSize
    let window = NSWindow(contentViewController: controller)
    window.layoutIfNeeded()
    RunLoop.main.run(until: .now + 0.2)
    window.setContentSize(controller.preferredContentSize)
    window.layoutIfNeeded()
    RunLoop.main.run(until: .now + 0.2)
    return controller.view
  }

  private func scrollViews(wrappingAnotherIn view: NSView) -> [NSScrollView] {
    let nested = view.subviews.flatMap(scrollViews(wrappingAnotherIn:))
    guard let scrollView = view as? NSScrollView, contains(NSScrollView.self, below: scrollView)
    else { return nested }
    return nested + [scrollView]
  }

  private func contains(_ type: NSView.Type, below view: NSView) -> Bool {
    view.subviews.contains { $0.isKind(of: type) || contains(type, below: $0) }
  }
}
