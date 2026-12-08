import AppKit
import GitHubMaxxerCore
import HammertimeUI
import SwiftUI

@main
struct GitHubMaxxerApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
  @FocusedBinding(\.destination) private var destination
  @FocusedValue(\.searchFocus) private var searchFocus
  private var model: AppModel { delegate.model }
  private var softwareUpdate: SoftwareUpdate { delegate.softwareUpdate }

  private var previewColorScheme: ColorScheme? {
    ProcessInfo.processInfo.arguments.contains("--preview-dark") ? .dark : nil
  }

  private var workspace: ActivityFilter? {
    guard case .activity(let filter) = destination, filter != .all else { return nil }
    return filter
  }

  var body: some Scene {
    Window("Hammertime", id: "main") {
      RootView().environment(model).environment(softwareUpdate)
        .preferredColorScheme(previewColorScheme)
    }
    .defaultSize(width: 1120, height: 800)
    .defaultLaunchBehavior(model.opensWindowAtLaunch ? .presented : .suppressed)
    .commands {
      CommandGroup(replacing: .newItem) {}
      CommandGroup(replacing: .appSettings) {
        SettingsButton().keyboardShortcut(",", modifiers: .command).environment(model)
      }
      SidebarCommands()
      CommandGroup(after: .sidebar) {
        Divider()
        RefreshButton().keyboardShortcut("r", modifiers: .command).environment(model)
        Divider()
        Button("Previous Page") { destination = destination?.step(-1, through: model.activities) }
          .keyboardShortcut("[", modifiers: [.command, .shift])
          .disabled(destination == nil)
        Button("Next Page") { destination = destination?.step(1, through: model.activities) }
          .keyboardShortcut("]", modifiers: [.command, .shift])
          .disabled(destination == nil)
        Divider()
        ForEach(Array(model.activities.prefix(9).enumerated()), id: \.element) { index, filter in
          Button(model.title(for: filter)) { destination = .activity(filter) }
            .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
            .disabled(destination == nil)
        }
      }
      CommandMenu("Workspace") {
        if let workspace {
          WorkspaceMenu(workspace: workspace).environment(model)
        } else {
          Button("No Workspace Selected") {}.disabled(true)
        }
      }
      CommandGroup(after: .textEditing) {
        Button("Find…") { searchFocus?.wrappedValue = true }
          .keyboardShortcut("f", modifiers: .command)
          .disabled(searchFocus == nil)
      }
      CommandGroup(after: .appInfo) {
        UpdateButton(softwareUpdate: softwareUpdate)
      }
      CommandGroup(replacing: .help) {
        Link(
          "Hammertime on GitHub",
          destination: URL(string: "https://github.com/ethanyxchen/github-maxxer")!)
      }
    }
    Settings {
      SettingsView().environment(model).environment(softwareUpdate)
        .preferredColorScheme(previewColorScheme)
    }
    .windowResizability(.contentSize)
    MenuBarExtra {
      MenuBarView(softwareUpdate: softwareUpdate).environment(model)
    } label: {
      MenuBarLabel().environment(model)
    }
  }
}

private struct MenuBarLabel: View {
  @Environment(AppModel.self) private var model
  @Environment(\.openWindow) private var openWindow

  var body: some View {
    let today = model.progress(for: .day)
    Group {
      if !model.notices.isEmpty {
        Image(nsImage: .attentionMark)
      } else if model.isReached(.day) {
        Image(systemName: "checkmark.circle.fill")
      } else {
        Image.mark
      }
      Text(model.countsOnly ? "\(today.count)" : "\(today.count)/\(today.target)")
    }
    .onReceive(NotificationCenter.default.publisher(for: .reopenHammertime)) { _ in
      openWindow(id: "main")
      NSApplication.shared.activate(ignoringOtherApps: true)
    }
  }
}

private struct UpdateButton: View {
  let softwareUpdate: SoftwareUpdate

  var body: some View {
    Button("Check for Updates…") { softwareUpdate.check() }
      .disabled(!softwareUpdate.canCheck)
  }
}

private struct MenuBarView: View {
  let softwareUpdate: SoftwareUpdate
  @Environment(AppModel.self) private var model
  @Environment(\.openWindow) private var openWindow
  @Environment(\.openSettings) private var openSettings

  var body: some View {
    if !model.notices.isEmpty {
      Section("Needs Attention") {
        ForEach(model.notices) { notice in
          Button {
            model.show(notice)
            if notice.signIn == nil { openSettings() } else { openWindow(id: "main") }
            NSApplication.shared.activate(ignoringOtherApps: true)
          } label: {
            Text(notice.title)
            Text(notice.detail)
          }
        }
      }
      Divider()
    }
    Section(GoalPeriod.day.title) {
      ForEach(model.workspaces, id: \.self) { workspace in
        let progress = model.progress(for: .day, filter: workspace)
        if model.countsOnly {
          let merged = String(inflecting: "^[\(progress.count) PR](inflect: true)")
          Text("\(model.title(for: workspace)): \(merged)")
        } else {
          Text("\(model.title(for: workspace)): \(progress.count) / \(progress.target) PRs")
        }
      }
    }
    Divider()
    if !model.pullRequests.isEmpty {
      Section("Recently Merged") {
        ForEach(model.pullRequests.prefix(3)) { pull in
          Link(destination: pull.url) {
            Text(pull.title.count > 44 ? "\(pull.title.prefix(43))…" : pull.title)
            Text("\(pull.repository.name) #\(String(pull.number)) · \(pull.age(at: model.now))")
          }
        }
      }
      Divider()
    }
    Button("Open Hammertime") {
      openWindow(id: "main")
      NSApplication.shared.activate(ignoringOtherApps: true)
    }
    UpdateButton(softwareUpdate: softwareUpdate)
    RefreshButton()
    SettingsButton()
    Divider()
    Button("Quit Hammertime") { NSApplication.shared.terminate(nil) }
  }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
  let model = AppModel(
    preview: ProcessInfo.processInfo.arguments.contains("--preview")
      || ProcessInfo.processInfo.arguments.contains("--preview-dark"))
  let softwareUpdate = SoftwareUpdate()
  private let telemetry = Telemetry()
  private var banner: MergeBanner?
  private var smash: ScreenSmash?
  private var notifier: NoticeNotifier?

  func applicationWillFinishLaunching(_ notification: Notification) {
    DockIcon.apply()
  }

  func applicationDidFinishLaunching(_ notification: Notification) {
    banner = MergeBanner(model: model)
    smash = ScreenSmash(model: model)
    model.startRefreshing()
    if ProcessInfo.processInfo.arguments.contains("--verify-github") {
      Task {
        do {
          let token = try await GitHubCLI.token()
          let client = GitHubClient(token: token)
          let now = Date.now
          async let repositories = client.repositories()
          async let pulls = client.mergedPullRequests(
            from: Activity.historyInterval(endingAt: now).start, through: now)
          let profile = try await client.profile()
          print(
            "GitHub integration verified for @\(profile.login): \(try await repositories.count) repositories, \(try await pulls.count) merged PRs."
          )
          exit(0)
        } catch {
          print("GitHub verification failed: \(error.localizedDescription)")
          exit(1)
        }
      }
    } else {
      if !model.isPreview { telemetry.start() }
      notifier = NoticeNotifier(model: model)
      if model.opensWindowAtLaunch, !ProcessInfo.processInfo.arguments.contains("--no-activate") {
        NSApplication.shared.activate(ignoringOtherApps: true)
      }
    }
  }

  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
    NotificationCenter.default.post(name: .reopenHammertime, object: nil)
    return false
  }
}

extension Notification.Name {
  static let reopenHammertime = Notification.Name("reopenHammertime")
}
