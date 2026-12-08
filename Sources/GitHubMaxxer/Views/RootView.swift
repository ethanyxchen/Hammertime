import GitHubMaxxerCore
import HammertimeUI
import SwiftUI

enum Destination: Hashable {
  case activity(ActivityFilter)
  case repositories

  var title: String {
    switch self {
    case .activity(let filter): filter.title
    case .repositories: String(localized: "Repositories")
    }
  }

  var symbol: String {
    switch self {
    case .activity(.all): "square.stack"
    case .activity(.personal): "person"
    case .activity(.organization): "building.2"
    case .repositories: "folder"
    }
  }

  static func all(through activities: [ActivityFilter]) -> [Destination] {
    activities.map(Destination.activity) + [.repositories]
  }

  func step(_ offset: Int, through activities: [ActivityFilter]) -> Destination {
    let all = Destination.all(through: activities)
    guard let index = all.firstIndex(of: self) else { return self }
    return all[(index + offset + all.count) % all.count]
  }
}

extension FocusedValues {
  @Entry var destination: Binding<Destination>?
  @Entry var searchFocus: FocusState<Bool>.Binding?
}

private struct Findable: ViewModifier {
  @FocusState private var isFocused: Bool
  @Environment(\.isEnabled) private var isEnabled

  func body(content: Content) -> some View {
    content.searchFocused($isFocused)
      .focusedSceneValue(\.searchFocus, isEnabled ? $isFocused : nil)
  }
}

extension View {
  func findable() -> some View { modifier(Findable()) }
}

struct RootView: View {
  private static let minimumWidth: CGFloat = 860
  private static let sidebarWidth: CGFloat = 270

  @Environment(AppModel.self) private var model
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.appearsActive) private var appearsActive
  @State private var newName = ""
  @State private var showsShortcuts = false
  @State private var search = ""

  var body: some View {
    Group {
      if model.isOnboarding {
        OnboardingView().toolbar(removing: .title)
      } else {
        navigation
      }
    }
    .overlay {
      HammerSlam(landing: model.landing, hammer: model.hammer(for: model.landing))
        .ignoresSafeArea()
    }
    .connectionSheet(Bindable(model).connectionDraft)
    .onChange(of: scenePhase) { _, phase in
      if phase == .active { Task { await model.refresh() } }
    }
    .alert(
      "Rename \(model.renamingOrganization ?? "")",
      isPresented: Binding(
        get: { model.renamingOrganization != nil },
        set: { if !$0 { model.renamingOrganization = nil } })
    ) {
      TextField("Name", text: $newName)
      Button("Rename") {
        if let owner = model.renamingOrganization { model.renameOrganization(owner, to: newName) }
      }
      .keyboardShortcut(.defaultAction)
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("The new name only appears in Hammertime.")
    }
    .onChange(of: model.renamingOrganization) { _, owner in
      if let owner { newName = model.displayName(for: owner) }
    }
    .onChange(of: model.activities) { _, activities in
      if case .activity(let filter) = model.destination, !activities.contains(filter) {
        model.destination = .activity(.all)
      }
    }
    .onChange(of: appearsActive, initial: true) { _, active in model.setFocused(active) }
    .onDisappear { model.setFocused(false) }
    .frame(minWidth: Self.minimumWidth, minHeight: 680)
  }

  private var navigation: some View {
    NavigationSplitView {
      List(selection: Bindable(model).destination) {
        Section("Activity") {
          row(.activity(.all))
          if model.countsPersonal {
            row(.activity(.personal)).contextMenu { WorkspaceMenu(workspace: .personal) }
          }
          ForEach(model.sidebarOrganizations, id: \.self) { owner in
            row(.activity(.organization(owner)))
              .contextMenu { WorkspaceMenu(workspace: .organization(owner)) }
          }
        }
        Section("Manage") {
          row(.repositories)
        }
      }
      .background(
        SidebarResizeBehavior(minimumWidthWithSidebar: Self.minimumWidth + Self.sidebarWidth)
      )
      .navigationSplitViewColumnWidth(min: 190, ideal: 220, max: Self.sidebarWidth)
      .safeAreaInset(edge: .bottom, spacing: 0) { SidebarFooter() }
    } detail: {
      VStack(spacing: 0) {
        if model.isPreview {
          HStack {
            Label("Preview", systemImage: "eye")
            Text("Sample activity · no account connected").foregroundStyle(.secondary)
            Spacer()
          }
          .font(.caption).padding(.horizontal, Spacing.xLarge).padding(.vertical, Spacing.small)
          .background(.quaternary)
        }
        content.frame(maxWidth: .infinity, maxHeight: .infinity)
      }
      .navigationTitle(title(for: model.destination))
      .toolbar(removing: .title)
      .toolbar {
        ToolbarSpacer(.flexible)
        ToolbarItem(placement: .primaryAction) {
          if model.isRefreshing {
            ProgressView().controlSize(.small)
              .help("Refreshing GitHub activity")
              .accessibilityLabel("Refreshing GitHub activity")
          } else {
            RefreshButton().help("Refresh GitHub activity (⌘R)")
          }
        }
      }
    }
    .navigationSplitViewStyle(.balanced)
    .searchable(text: $search, placement: .toolbar, prompt: searchPrompt)
    .findable()
    .onChange(of: model.destination) { search = "" }
    .focusedSceneValue(\.destination, Bindable(model).destination)
    .onModifierKeysChanged(mask: .command) { _, keys in showsShortcuts = keys.contains(.command) }
  }

  private func row(_ destination: Destination) -> some View {
    HStack {
      Label(title(for: destination), systemImage: symbol(for: destination))
      Spacer(minLength: 0)
      if isPinned(destination) {
        Image(systemName: "pin.fill").font(.caption2).foregroundStyle(.secondary)
          .accessibilityLabel("Pinned")
      }
      if let shortcut = shortcut(for: destination) {
        Text("⌘\(shortcut)").font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
      }
    }
    .listItemTint(tint(for: destination))
    .tag(destination)
  }

  private var searchPrompt: String {
    model.destination == .repositories
      ? String(localized: "Find a repository or owner") : String(localized: "Search merges")
  }

  private func title(for destination: Destination) -> String {
    guard case .activity(let filter) = destination else { return destination.title }
    return model.title(for: filter)
  }

  private func symbol(for destination: Destination) -> String {
    guard case .activity(.organization(let owner)) = destination, model.isPerson(owner) else {
      return destination.symbol
    }
    return "person.circle"
  }

  private func tint(for destination: Destination) -> Color? {
    guard case .activity(let filter) = destination, filter != .all else { return nil }
    return model.colour(for: filter)?.color
  }

  private func shortcut(for destination: Destination) -> Int? {
    guard showsShortcuts, case .activity(let filter) = destination,
      let index = model.activities.firstIndex(of: filter), index < 9
    else { return nil }
    return index + 1
  }

  private func isPinned(_ destination: Destination) -> Bool {
    guard case .activity(.organization(let owner)) = destination else { return false }
    return model.isPinned(owner)
  }

  private var content: some View {
    PageStack(
      key: model.destination, keys: Destination.all(through: model.activities),
      page: AnyView(page.environment(model))
    )
    .task(id: model.destination) {
      if model.destination == .repositories { await model.refreshRepositories() }
    }
  }

  @ViewBuilder
  private var page: some View {
    switch model.destination {
    case .activity(let filter):
      ActivityView(filter: filter, title: title(for: model.destination), search: search)
    case .repositories:
      VStack(spacing: 0) {
        PageTitle(title(for: model.destination)).padding([.horizontal, .top], Spacing.large)
        RepositoriesView(search: search)
      }
    }
  }
}

struct RefreshButton: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    Button("Refresh", systemImage: "arrow.clockwise") { Task { await model.refresh() } }
      .disabled(
        model.isRefreshing || model.isConnecting || model.connections.isEmpty || model.isPreview)
  }
}

struct WorkspaceMenu: View {
  @Environment(AppModel.self) private var model
  let workspace: ActivityFilter

  var body: some View {
    Picker(
      "Colour",
      selection: Binding(
        get: { model.colour(for: workspace) },
        set: { if let colour = $0 { model.setColour(colour, for: workspace) } })
    ) {
      ForEach(Swatch.allCases) { swatch in
        Label(swatch.title, systemImage: "circle.fill").tint(swatch.color).tag(Optional(swatch))
      }
    }
    .pickerStyle(.palette)
    if case .organization(let owner) = workspace {
      Divider()
      Button(model.isPinned(owner) ? "Unpin" : "Pin to Top") {
        model.setPinned(!model.isPinned(owner), organization: owner)
      }
      Button("Rename…") { model.renamingOrganization = owner }
      if model.displayName(for: owner) != owner {
        Button("Reset Name") { model.renameOrganization(owner, to: "") }
      }
      Divider()
      Button("Stop Counting", role: .destructive) { model.stopCounting(owner) }
    }
  }
}

private struct SidebarFooter: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    SettingsButton(pane: .accounts) {
      VStack(alignment: .leading, spacing: Spacing.xSmall) {
        HStack(spacing: Spacing.small) {
          Lamp(isOn: model.notices.isEmpty && model.lastUpdated != nil)
          Text(
            model.connections.count == 1
              ? model.connections[0].label
              : String(inflecting: "^[\(model.connections.count) account](inflect: true)")
          )
          .fontWeight(.medium).lineLimit(1)
          Spacer(minLength: 0)
          Image(systemName: "chevron.right").font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
        }
        Group {
          if !model.notices.isEmpty {
            Text("Needs attention")
          } else if let date = model.lastUpdated {
            Text(
              "Updated \(Text(.currentDate, format: .reference(to: date, allowedFields: [.minute, .hour, .day])))"
            )
          } else {
            Text("Updating…")
          }
        }
        .font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
        .padding(.leading, Spacing.large)
      }
      .padding(.horizontal, Spacing.large).padding(.vertical, Spacing.medium)
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .background(.bar)
    .help("Account settings")
    .accessibilityHint("Opens account settings")
  }
}
