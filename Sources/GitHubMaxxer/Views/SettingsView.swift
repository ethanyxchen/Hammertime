import AppKit
import GitHubMaxxerCore
import HammertimeUI
import SwiftUI

enum SettingsPane: Hashable, CaseIterable {
  case tracking, accounts, app

  static let maxHeight: CGFloat = 560

  var title: String {
    switch self {
    case .tracking: String(localized: "Tracking")
    case .accounts: String(localized: "Accounts")
    case .app: String(localized: "App")
    }
  }

  var symbol: String {
    switch self {
    case .tracking: "chart.bar.xaxis"
    case .accounts: "person.crop.circle"
    case .app: "gearshape"
    }
  }
}

struct SettingsButton<Title: View>: View {
  @Environment(AppModel.self) private var model
  @Environment(\.openSettings) private var openSettings
  var pane: SettingsPane?
  @ViewBuilder let title: Title

  var body: some View {
    Button {
      if let pane { model.settingsPane = pane }
      openSettings()
      NSApplication.shared.activate(ignoringOtherApps: true)
    } label: {
      title
    }
    .disabled(model.isOnboarding)
  }
}

extension SettingsButton where Title == Text {
  init() { self.init { Text("Settings…") } }
}

struct SettingsView: View {
  @Environment(AppModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.openWindow) private var openWindow

  var body: some View {
    Group {
      if model.isOnboarding {
        ContentUnavailableView {
          Label {
            Text("Finish setting up Hammertime")
          } icon: {
            Image.mark
          }
        } description: {
          Text("Settings are available once GitHub is connected.")
        } actions: {
          Button("Open Hammertime") { openWindow(id: "main") }
        }
        .padding(Spacing.xxLarge)
        .fixedSize(horizontal: false, vertical: true)
      } else {
        TabView(selection: Bindable(model).settingsPane) {
          ForEach(SettingsPane.allCases, id: \.self) { pane in
            Tab(pane.title, systemImage: pane.symbol, value: pane) {
              switch pane {
              case .tracking: TrackingSettings()
              case .accounts: AccountsSettings()
              case .app: AppSettings()
              }
            }
            .badge(pane == .accounts ? model.notices.count : 0)
          }
        }
      }
    }
    .frame(width: 540)
    .onChange(of: model.isOnboarding) { _, onboarding in
      guard onboarding else { return }
      dismiss()
      openWindow(id: "main")
    }
  }
}

extension View {
  func settingsPane() -> some View {
    let form = formStyle(.grouped).scrollDisabled(true)
    return HeightProposal(height: SettingsPane.maxHeight) {
      ViewThatFits(in: .vertical) {
        form.fixedSize(horizontal: false, vertical: true)
        ScrollView { form }
      }
    }
  }
}

private struct HeightProposal: Layout {
  let height: CGFloat

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    subviews[0].sizeThatFits(ProposedViewSize(width: proposal.width, height: height))
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    subviews[0].place(
      at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: height))
  }
}

private struct TrackingSettings: View {
  @Environment(AppModel.self) private var model
  @AppStorage(Soundtrack.mutedKey) private var isSlamSoundMuted = false

  var body: some View {
    Form {
      Section("Display and sound") {
        Toggle(
          "Show lines changed",
          isOn: Binding(get: { model.showsLineChanges }, set: { model.setShowsLineChanges($0) }))
        Toggle(
          "Merge celebration sound",
          isOn: Binding(get: { !isSlamSoundMuted }, set: { isSlamSoundMuted = !$0 }))
      }
      Section("Targets") {
        Toggle(
          "Use targets",
          isOn: Binding(get: { !model.countsOnly }, set: { model.setCountsOnly(!$0) }))
        if model.countsOnly { CountWindowRows() } else { TargetRows() }
      }
    }
    .settingsPane()
  }
}

private struct CountWindowRows: View {
  private enum Choice { case today, lastDays, month }

  @Environment(AppModel.self) private var model
  @State private var choosesDays = false
  @State private var customDays = 30

  private var choice: Choice {
    switch model.countWindow {
    case .month: .month
    case .lastDays(let days): choosesDays || days > 1 ? .lastDays : .today
    }
  }

  var body: some View {
    Picker(
      "Count",
      selection: Binding(
        get: { choice },
        set: { choice in
          choosesDays = choice == .lastDays
          switch choice {
          case .today: model.setCountWindow(.today)
          case .lastDays: model.setCountWindow(.days(customDays))
          case .month: model.setCountWindow(.month)
          }
        })
    ) {
      Text(CountWindow.today.title).tag(Choice.today)
      Text("Custom").tag(Choice.lastDays)
      Text(CountWindow.month.title).tag(Choice.month)
    }
    .onChange(of: model.countWindow, initial: true) { _, window in
      if case .lastDays(let days) = window, days > 1 { customDays = days }
    }
    if choice == .lastDays, case .lastDays(let days) = model.countWindow {
      LabeledContent("Last") {
        HStack(spacing: Spacing.xSmall) {
          NumberStepper("Days", value: days, in: CountWindow.dayRange) { days in
            guard choice == .lastDays else { return }
            model.setCountWindow(.days(days))
          }
          Text(days == 1 ? "day" : "days").foregroundStyle(.secondary)
        }
      }
    }
  }
}

private struct FailedRemoval {
  let connection: AccountConnection
  let reason: String
}

private struct AccountsSettings: View {
  @Environment(AppModel.self) private var model
  @State private var draft: ConnectionDraft?
  @State private var removing: AccountConnection?
  @State private var failedRemoval: FailedRemoval?

  var body: some View {
    Form {
      if !model.notices.isEmpty {
        Section("Needs attention") {
          ForEach(model.notices) { notice in
            LabeledContent {
              if let signIn = model.signInDraft(for: notice) {
                Button("Sign In Again") { draft = signIn }
              }
            } label: {
              Label {
                Text(notice.title)
                Text(notice.detail).textSelection(.enabled)
              } icon: {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
              }
            }
          }
        }
      }
      Section {
        ForEach(model.connections) { connection in
          LabeledContent {
            Menu("Manage \(connection.label)", systemImage: "ellipsis.circle") {
              Button("Reconnect…") { draft = ConnectionDraft(existing: connection) }
              Divider()
              Button("Disconnect…", role: .destructive) { removing = connection }
            }
            .labelStyle(.iconOnly).menuStyle(.borderlessButton).fixedSize()
            .help("Manage \(connection.label)")
            .disabled(model.isPreview)
          } label: {
            Label {
              ConnectionNameField(connection: connection)
              Link("@\(connection.profile.login)", destination: connection.profileURL)
            } icon: {
              Image(systemName: "person.crop.circle.fill").foregroundStyle(.secondary)
            }
          }
        }
      } header: {
        Text("GitHub accounts")
      } footer: {
        HStack {
          Spacer()
          Button("Add GitHub Connection…") { draft = ConnectionDraft() }
            .disabled(model.isPreview)
        }
      }
      Section("Activity") {
        LabeledContent("Refresh", value: String(localized: "Every minute while the app is running"))
        LabeledContent("History", value: String(localized: "Merged PRs from the last 90 days"))
      }
    }
    .settingsPane()
    .connectionSheet($draft)
    .confirmationDialog(
      "Disconnect \(removing?.label ?? "GitHub")?",
      isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
      titleVisibility: .visible
    ) {
      Button("Disconnect", role: .destructive) {
        if let removing { remove(removing) }
        removing = nil
      }
    } message: {
      Text("This removes the saved credential and activity for this connection from your Mac.")
    }
    .alert(
      "Couldn't disconnect \(failedRemoval?.connection.label ?? "GitHub")",
      isPresented: Binding(get: { failedRemoval != nil }, set: { if !$0 { failedRemoval = nil } }),
      presenting: failedRemoval
    ) { failed in
      Button("Try Again") { Task { remove(failed.connection) } }
      Button("Cancel", role: .cancel) {}
    } message: { failed in
      Text("\(failed.reason) Try again, or quit and reopen Hammertime if it keeps failing.")
    }
  }

  private func remove(_ connection: AccountConnection) {
    do {
      try model.remove(connection.id)
    } catch {
      failedRemoval = FailedRemoval(connection: connection, reason: error.localizedDescription)
    }
  }
}

private struct AppSettings: View {
  @Environment(AppModel.self) private var model
  @Environment(SoftwareUpdate.self) private var softwareUpdate
  @Environment(\.appearsActive) private var appearsActive
  @State private var opensAtLogin = false
  @AppStorage(DockIcon.shownKey) private var showsDockIcon = false

  var body: some View {
    Form {
      Section("System") {
        Toggle(
          "Open at login",
          isOn: Binding(
            get: { opensAtLogin },
            set: {
              LoginItem.setEnabled($0)
              opensAtLogin = LoginItem.isEnabled
            }))
        Toggle("Show in Dock", isOn: Binding(get: { showsDockIcon }, set: { DockIcon.show($0) }))
        Toggle(
          "Sync settings with GitHub",
          isOn: Binding(get: { model.syncsSettings }, set: { model.setSyncsSettings($0) }))
      }
      .disabled(model.isPreview)
      Section("Software update") {
        Toggle("Check automatically", isOn: Bindable(softwareUpdate).checksAutomatically)
          .disabled(model.isPreview)
        LabeledContent("Latest version") {
          Button("Check for Updates…") { softwareUpdate.check() }
            .disabled(!softwareUpdate.canCheck || model.isPreview)
        }
      }
    }
    .settingsPane()
    .onChange(of: appearsActive, initial: true) { opensAtLogin = LoginItem.isEnabled }
  }
}

struct TargetRows: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    ForEach(model.workspaces, id: \.self) { TargetRow(workspace: $0) }
    LabeledContent(ActivityFilter.all.title) {
      let total = model.goals(for: .all)
      Text("\(total.daily) a day · \(total.weekly) a week · \(total.monthly) a month")
        .monospacedDigit()
    }
  }
}

private struct TargetRow: View {
  @Environment(AppModel.self) private var model
  let workspace: ActivityFilter

  var body: some View {
    let title = model.title(for: workspace)
    LabeledContent {
      HStack(spacing: Spacing.xSmall) {
        NumberStepper(
          "\(title) daily target", value: model.goals(for: workspace).daily, in: Goals.dailyRange
        ) { model.setDailyGoal($0, for: workspace) }
        Text("PRs").foregroundStyle(.secondary)
      }
    } label: {
      Label {
        Text(title)
      } icon: {
        ColourChip(model.colour(for: workspace)?.color ?? .primary)
      }
    }
  }
}

private struct ConnectionNameField: View {
  @Environment(AppModel.self) private var model
  let connection: AccountConnection
  @State private var name: String
  @FocusState private var isFocused: Bool

  init(connection: AccountConnection) {
    self.connection = connection
    _name = State(initialValue: connection.label)
  }

  var body: some View {
    TextField("Connection name", text: $name)
      .labelsHidden().accessibilityLabel("Connection name")
      .textFieldStyle(.plain)
      .focused($isFocused)
      .onSubmit { model.rename(name, id: connection.id) }
      .onChange(of: isFocused) { _, focused in
        if !focused { model.rename(name, id: connection.id) }
      }
      .onDisappear { model.rename(name, id: connection.id) }
  }
}
