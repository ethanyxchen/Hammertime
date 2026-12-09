import AppKit
import Foundation
import GitHubMaxxerCore
import HammertimeUI
import Observation
import os

struct AccountConnection: Codable, Identifiable {
  let id: UUID
  var label: String
  var profile: GitHubProfile
  var scope: RepositoryScope
  var snapshot: GitHubSnapshot

  var profileURL: URL { URL(string: "https://github.com/\(profile.login)")! }
}

private struct Roster {
  let personalLogins: Set<String>
  let pullRequests: [MergedPullRequest]
  let organizations: [String]
  let people: Set<String>
  let countsPersonal: Bool

  init(_ connections: [AccountConnection]) {
    let personalLogins = Set(connections.map(\.profile.login))
    let owners = connections.flatMap { account in
      account.snapshot.visibleRepositories.filter(account.scope.includes).map(\.owner)
    }
    let isPersonal = { (owner: String) in
      personalLogins.contains { $0.caseInsensitiveCompare(owner) == .orderedSame }
    }
    self.personalLogins = personalLogins
    pullRequests = Activity.mergedPullRequests(
      from: connections.map {
        ScopedActivity(pullRequests: $0.snapshot.pullRequests, scope: $0.scope)
      })
    organizations = Dictionary(
      owners.filter { !isPersonal($0) }.map { (OrganizationPreferences.key($0), $0) }
    ) { first, _ in first }
    .values.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    people = Set(
      connections.flatMap(\.snapshot.visibleRepositories)
        .filter { $0.ownerKind != .organization }
        .map { OrganizationPreferences.key($0.owner) })
    countsPersonal = owners.contains(where: isPersonal)
  }
}

struct OrganizationPreferences: Codable, Equatable {
  var pinned: [String] = []
  var names: [String: String] = [:]

  static func key(_ organization: String) -> String { organization.lowercased() }

  var normalized: OrganizationPreferences {
    var seen = Set<String>()
    return OrganizationPreferences(
      pinned: pinned.map(Self.key).filter { seen.insert($0).inserted },
      names: Dictionary(names.map { (Self.key($0.key), $0.value) }) { first, _ in first })
  }
}

struct Landing: Equatable {
  static let celebration: TimeInterval = 2.5
  let pullRequests: Set<String>
  let date: Date
  let reveal: Date

  var slam: Date? { reveal > date ? date : nil }
}

extension Landing {
  init(_ arrived: Set<String>, joining previous: Landing?, since started: Date) {
    if let previous, previous.date >= started {
      self.init(
        pullRequests: previous.pullRequests.union(arrived), date: previous.date,
        reveal: previous.reveal)
    } else {
      let date = Date.now
      let delay =
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : Landing.celebration
      self.init(pullRequests: arrived, date: date, reveal: date.addingTimeInterval(delay))
    }
  }
}

struct Workspace: Codable, Equatable {
  var goals = Goals()
  var colour = Swatch.terracotta
}

struct Workspaces: Codable, Equatable {
  var personal = Workspace()
  var organizations: [String: Workspace] = [:]
  var countsOnly = true
  var showsLineChanges = true
  var countWindow = CountWindow.today

  subscript(filter: ActivityFilter) -> Workspace? {
    get {
      switch filter {
      case .all: nil
      case .personal: personal
      case .organization(let owner): organizations[OrganizationPreferences.key(owner)]
      }
    }
    set {
      guard let newValue else { return }
      switch filter {
      case .all: return
      case .personal: personal = newValue
      case .organization(let owner): organizations[OrganizationPreferences.key(owner)] = newValue
      }
    }
  }

  var unusedColour: Swatch {
    let used = [personal.colour] + organizations.values.map(\.colour)
    return Swatch.allCases.min { colour, other in
      used.count { $0 == colour } < used.count { $0 == other }
    }!
  }
}

extension Workspaces {
  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    personal = try container.decode(Workspace.self, forKey: .personal)
    organizations = try container.decode([String: Workspace].self, forKey: .organizations)
    countsOnly = try container.decodeIfPresent(Bool.self, forKey: .countsOnly) ?? false
    showsLineChanges =
      try container.decodeIfPresent(Bool.self, forKey: .showsLineChanges) ?? true
    countWindow =
      try container.decodeIfPresent(CountWindow.self, forKey: .countWindow) ?? .today
  }
}

struct Notice: Identifiable, Equatable {
  let id: String
  let title: String
  let detail: String
  var signIn: UUID?
}

struct SyncedSettings: Codable, Equatable {
  static let file = "hammertime.json"
  static let description = "Hammertime settings"
  var workspaces: Workspaces
  var organizations: OrganizationPreferences
  var scopes: [String: RepositoryScope]
}

extension SyncedSettings {
  init(_ gist: Gist) throws {
    self = try JSONDecoder().decode(SyncedSettings.self, from: Data(gist.content.utf8))
  }

  func merging(_ remote: SyncedSettings, since base: SyncedSettings) -> SyncedSettings {
    SyncedSettings(
      workspaces: workspaces.merging(remote.workspaces, since: base.workspaces),
      organizations: organizations.merging(remote.organizations, since: base.organizations),
      scopes: scopes.merging(remote.scopes, since: base.scopes))
  }

  func content() throws -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    return String(decoding: try encoder.encode(self), as: UTF8.self)
  }
}

private protocol Mergeable: Equatable {
  func merging(_ remote: Self, since base: Self) -> Self
}

extension Mergeable {
  func merging(_ remote: Self, since base: Self) -> Self { self == base ? remote : self }
}

extension Bool: Mergeable {}
extension String: Mergeable {}
extension Array: Mergeable where Element: Equatable {}
extension Goals: Mergeable {}
extension Swatch: Mergeable {}
extension CountWindow: Mergeable {}
extension RepositoryScope: Mergeable {}

extension Dictionary: Mergeable where Value: Mergeable {
  func merging(_ remote: Self, since base: Self) -> Self {
    Set(keys).union(remote.keys).union(base.keys).reduce(into: [:]) { merged, key in
      switch (self[key], remote[key], base[key]) {
      case (let local?, let remote?, let base?): merged[key] = local.merging(remote, since: base)
      case (let local, let remote, let base): merged[key] = local == base ? remote : local
      }
    }
  }
}

extension Workspace: Mergeable {
  func merging(_ remote: Workspace, since base: Workspace) -> Workspace {
    Workspace(
      goals: goals.merging(remote.goals, since: base.goals),
      colour: colour.merging(remote.colour, since: base.colour))
  }
}

extension Workspaces: Mergeable {
  func merging(_ remote: Workspaces, since base: Workspaces) -> Workspaces {
    Workspaces(
      personal: personal.merging(remote.personal, since: base.personal),
      organizations: organizations.merging(remote.organizations, since: base.organizations),
      countsOnly: countsOnly.merging(remote.countsOnly, since: base.countsOnly),
      showsLineChanges: showsLineChanges.merging(
        remote.showsLineChanges, since: base.showsLineChanges),
      countWindow: countWindow.merging(remote.countWindow, since: base.countWindow))
  }
}

extension OrganizationPreferences: Mergeable {
  func merging(_ remote: OrganizationPreferences, since base: OrganizationPreferences)
    -> OrganizationPreferences
  {
    OrganizationPreferences(
      pinned: pinned.merging(remote.pinned, since: base.pinned),
      names: names.merging(remote.names, since: base.names))
  }
}

private struct SyncedGist: Codable {
  let account: UUID
  let gist: Gist
}

enum OnboardingStep: Int, Codable, Comparable {
  case connect, counting, menuBar

  static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

  var next: Self? { Self(rawValue: rawValue + 1) }
  var previous: Self? { Self(rawValue: rawValue - 1) }
}

private struct SavedState: Codable {
  var onboarding: OnboardingStep?
  var workspaces = Workspaces()
  var connections: [AccountConnection] = []
  var organizations = OrganizationPreferences()
  var synced: SyncedGist?
  var syncsSettings = true
}

extension SavedState {
  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    onboarding = try container.decodeIfPresent(OnboardingStep.self, forKey: .onboarding)
    workspaces = try container.decodeIfPresent(Workspaces.self, forKey: .workspaces) ?? Workspaces()
    connections = try container.decode([AccountConnection].self, forKey: .connections)
    organizations =
      try container.decodeIfPresent(OrganizationPreferences.self, forKey: .organizations)
      ?? OrganizationPreferences()
    synced = try container.decodeIfPresent(SyncedGist.self, forKey: .synced)
    syncsSettings = try container.decodeIfPresent(Bool.self, forKey: .syncsSettings) ?? true
  }
}

@MainActor
@Observable
final class AppModel {
  var destination: Destination = .activity(.all)
  var settingsPane = SettingsPane.tracking
  var connectionDraft: ConnectionDraft?
  var renamingOrganization: String?
  private(set) var onboarding: OnboardingStep? = .connect
  private(set) var connections: [AccountConnection] = [] {
    didSet { roster = Roster(connections) }
  }
  private var roster = Roster([])
  private(set) var workspaceSettings = Workspaces()
  private(set) var organizationPreferences = OrganizationPreferences()
  private(set) var syncsSettings = true
  private(set) var isRefreshing = false
  private(set) var isConnecting = false
  private var connectionErrors: [UUID: any Error] = [:]
  private var hiddenOrganizations: [UUID: [String: String]] = [:]
  private var storageNotice: Notice?
  private var syncNotice: Notice?
  private(set) var now = Date.now
  private(set) var landing: Landing?
  private(set) var icons: [String: NSImage] = [:]
  private var held: Landing?
  private var isFocused = false
  let isPreview: Bool
  private let credentials: any CredentialStorage
  private let session: URLSession
  private let stateURL: URL
  private var refreshTask: Task<Void, Never>?
  private var synced: SyncedGist?
  private var syncTask: Task<Void, Never>?
  private var syncPending = false

  init(
    preview: Bool = false, stateURL: URL? = nil,
    credentials: any CredentialStorage = CredentialStore(),
    session: URLSession = .shared
  ) {
    isPreview = preview
    self.credentials = credentials
    self.session = session
    self.stateURL =
      stateURL
      ?? URL.applicationSupportDirectory
      .appending(path: "Hammertime", directoryHint: .isDirectory)
      .appending(path: "state.json")
    if preview {
      onboarding = nil
      connections = PreviewData.connections(now: now)
      workspaceSettings.personal.goals = Goals(daily: 2)
      workspaceSettings.organizations["northstar"] = Workspace(
        goals: Goals(daily: 3), colour: .slate)
    } else if FileManager.default.fileExists(atPath: self.stateURL.path) {
      do {
        let state = try JSONDecoder().decode(SavedState.self, from: Data(contentsOf: self.stateURL))
        onboarding = state.connections.isEmpty ? .connect : state.onboarding
        workspaceSettings = state.workspaces
        connections = state.connections
        organizationPreferences = state.organizations
        synced = state.synced
        syncsSettings = state.syncsSettings
      } catch {
        storageNotice = Notice(
          id: "storage", title: String(localized: "Saved activity couldn't be loaded"),
          detail: error.localizedDescription)
      }
    }
    roster = Roster(connections)
    if !preview { reconcileOrganizations() }
  }

  var pullRequests: [MergedPullRequest] {
    let pending = landing.flatMap { $0.reveal > now ? $0.pullRequests : nil } ?? []
    let withheld = pending.union(held?.pullRequests ?? [])
    return merged.filter { !withheld.contains($0.id) }
  }

  func pullRequests(in landing: Landing) -> [MergedPullRequest] {
    merged.filter { landing.pullRequests.contains($0.id) }
  }

  var banner: Landing? { held.flatMap { pullRequests(in: $0).isEmpty ? nil : $0 } }

  static let smashingLines =
    ProcessInfo.processInfo.arguments.contains("--smash-every-merge") ? 0 : 100_000

  var smash: Date? {
    [landing, held].compactMap { $0 }
      .filter { pullRequests(in: $0).contains { $0.changedLines > Self.smashingLines } }
      .compactMap(\.slam).max()
  }

  func hammer(for landing: Landing?) -> Date? {
    landing?.slam.flatMap { $0 == smash ? nil : $0 }
  }

  var isOnboarding: Bool {
    onboarding != nil
      || landing.map { $0.pullRequests.isEmpty && $0.slam != nil && $0.reveal > now } == true
  }

  private var merged: [MergedPullRequest] {
    let interval = Activity.historyInterval(endingAt: now)
    return roster.pullRequests.filter { interval.contains($0.mergedAt) }
  }

  var organizations: [String] { roster.organizations }

  func isPerson(_ owner: String) -> Bool {
    roster.people.contains(OrganizationPreferences.key(owner))
  }

  var sidebarOrganizations: [String] {
    organizationPreferences.pinned.compactMap { key in
      organizations.first { OrganizationPreferences.key($0) == key }
    } + organizations.filter { !isPinned($0) }
  }

  var countsPersonal: Bool { roster.countsPersonal }

  var opensWindowAtLaunch: Bool { onboarding != nil || isPreview }

  func advanceOnboarding() {
    guard let onboarding else { return }
    self.onboarding = onboarding.next
    if self.onboarding == nil { slam(Landing([], joining: nil, since: now)) }
    save()
  }

  func returnOnboarding() {
    onboarding = onboarding?.previous
    save()
  }

  var workspaces: [ActivityFilter] {
    (countsPersonal ? [.personal] : []) + sidebarOrganizations.map(ActivityFilter.organization)
  }

  var activities: [ActivityFilter] { [.all] + workspaces }

  func title(for filter: ActivityFilter) -> String {
    guard case .organization(let owner) = filter else { return filter.title }
    return displayName(for: owner)
  }

  func goals(for filter: ActivityFilter) -> Goals {
    switch filter {
    case .all: Goals(daily: workspaces.map { goals(for: $0).daily }.reduce(0, +))
    case .personal, .organization: workspaceSettings[filter]?.goals ?? Goals()
    }
  }

  func colour(for filter: ActivityFilter) -> Swatch? {
    workspaceSettings[filter]?.colour
  }

  func setDailyGoal(_ value: Int, for filter: ActivityFilter) {
    workspaceSettings[filter]?.goals = Goals(clamping: value)
    persist()
  }

  var countsOnly: Bool { workspaceSettings.countsOnly }

  func setCountsOnly(_ countsOnly: Bool) {
    workspaceSettings.countsOnly = countsOnly
    persist()
  }

  var showsLineChanges: Bool { workspaceSettings.showsLineChanges }

  func setShowsLineChanges(_ showsLineChanges: Bool) {
    workspaceSettings.showsLineChanges = showsLineChanges
    persist()
  }

  var countWindow: CountWindow { workspaceSettings.countWindow }

  func setCountWindow(_ countWindow: CountWindow) {
    workspaceSettings.countWindow = countWindow
    persist()
  }

  func tally(for filter: ActivityFilter = .all) -> Int {
    countWindow.pullRequests(
      in: filter.pullRequests(in: merged, personalLogins: personalLogins), now: now
    ).count
  }

  func setSyncsSettings(_ syncsSettings: Bool) {
    self.syncsSettings = syncsSettings
    persist()
  }

  func setColour(_ colour: Swatch, for filter: ActivityFilter) {
    workspaceSettings[filter]?.colour = colour
    persist()
  }

  func displayName(for organization: String) -> String {
    organizationPreferences.names[OrganizationPreferences.key(organization)] ?? organization
  }

  func isPinned(_ organization: String) -> Bool {
    organizationPreferences.pinned.contains(OrganizationPreferences.key(organization))
  }

  func setPinned(_ pinned: Bool, organization: String) {
    let key = OrganizationPreferences.key(organization)
    organizationPreferences.pinned.removeAll { $0 == key }
    if pinned { organizationPreferences.pinned.append(key) }
    persist()
  }

  func setCoverage(_ coverage: RepositoryScope.Coverage, owner: String, for id: UUID) {
    guard let account = connections.first(where: { $0.id == id }) else { return }
    setScope(
      account.scope.covering(owner, coverage, among: account.snapshot.visibleRepositories), for: id)
  }

  func stopCounting(_ owner: String) {
    for account in connections { setCoverage(.none, owner: owner, for: account.id) }
  }

  func renameOrganization(_ organization: String, to name: String) {
    let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
    organizationPreferences.names[OrganizationPreferences.key(organization)] =
      name.isEmpty ? nil : name
    persist()
  }

  func pullRequests(for filter: ActivityFilter) -> [MergedPullRequest] {
    filter.pullRequests(in: pullRequests, personalLogins: personalLogins)
  }

  func pullRequests(for filter: ActivityFilter, in pulls: [MergedPullRequest])
    -> [MergedPullRequest]
  {
    filter.pullRequests(in: pulls, personalLogins: personalLogins)
  }

  private var personalLogins: Set<String> { roster.personalLogins }

  var lastUpdated: Date? { connections.map { $0.snapshot.fetchedAt }.min() }
  var notices: [Notice] {
    [storageNotice, syncNotice].compactMap(\.self) + connections.flatMap(notices)
  }

  func show(_ notice: Notice) {
    guard let draft = signInDraft(for: notice) else {
      settingsPane = .accounts
      return
    }
    connectionDraft = draft
  }

  func signInDraft(for notice: Notice) -> ConnectionDraft? {
    notice.signIn.map { id in
      ConnectionDraft(existing: connections.first { $0.id == id }, signsIn: true)
    }
  }

  private func notices(for account: AccountConnection) -> [Notice] {
    var notices: [Notice] = []
    if let error = connectionErrors[account.id] {
      let signIn = Self.needsSignIn(error)
      notices.append(
        Notice(
          id: "refresh-\(account.id)", title: "\(account.label) couldn't refresh",
          detail: error.localizedDescription, signIn: signIn ? account.id : nil))
      if signIn { return notices }
    }
    let unseen = unseenOrganizations(of: account)
    if !unseen.isEmpty {
      notices.append(
        Notice(
          id: "hidden-\(account.id)",
          title: String(localized: "Hammertime can't see \(unseen.formatted())"),
          detail: unseen.count == 1
            ? String(localized: "Sign in again and authorize it on GitHub.")
            : String(localized: "Sign in again and authorize them on GitHub."),
          signIn: account.id))
    }
    return notices
  }

  func hiddenOrganizations(of id: UUID) -> [String] {
    hiddenOrganizations[id, default: [:]].values
      .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
  }

  func unseenOrganizations(of account: AccountConnection) -> [String] {
    hiddenOrganizations(of: account.id).filter(account.scope.counts)
  }

  nonisolated private static func hiddenOrganizations(
    from client: GitHubClient, known: [String: String]
  ) async -> [String: String]? {
    guard let ids = try? await client.singleSignOnHiddenOrganizations() else { return nil }
    var logins: [String: String] = [:]
    for id in ids {
      if let login = known[id] {
        logins[id] = login
      } else {
        logins[id] = try? await client.organization(id)
      }
    }
    return logins
  }

  private var knownOrganizations: [String: String] {
    hiddenOrganizations.values.reduce(into: [:]) { $0.merge($1) { first, _ in first } }
  }

  private static func needsSignIn(_ error: any Error) -> Bool {
    switch error {
    case GitHubError.unauthorized, GitHubError.forbidden, CredentialError.invalidData,
      is SyncError:
      true
    default: false
    }
  }

  func progress(for period: GoalPeriod, filter: ActivityFilter = .all) -> GoalProgress {
    let pulls = filter.pullRequests(in: merged, personalLogins: personalLogins)
    return GoalProgress(
      count: period.pullRequests(in: pulls, now: now).count, target: goals(for: filter)[period])
  }

  func isReached(_ period: GoalPeriod, filter: ActivityFilter = .all) -> Bool {
    isReached(period, in: period.pullRequests(in: merged, now: now), filter: filter)
  }

  func isReached(_ period: GoalPeriod, in pulls: [MergedPullRequest], filter: ActivityFilter)
    -> Bool
  {
    !countsOnly && goals(for: filter)[period] > 0
      && (filter == .all ? workspaces : [filter]).allSatisfy { workspace in
        workspace.pullRequests(in: pulls, personalLogins: personalLogins).count
          >= goals(for: workspace)[period]
      }
  }

  func setScope(_ scope: RepositoryScope, for id: UUID) {
    guard let index = connections.firstIndex(where: { $0.id == id }) else { return }
    connections[index].scope = scope
    persist()
  }

  func rename(_ label: String, id: UUID) {
    guard let index = connections.firstIndex(where: { $0.id == id }) else { return }
    let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
    let name = trimmed.isEmpty ? connections[index].profile.login : trimmed
    guard connections[index].label != name else { return }
    connections[index].label = name
    persist()
  }

  func connect(token: String, replacing id: UUID? = nil) async throws {
    guard !isPreview else { return }
    guard !isConnecting else { throw ConnectionError.busy }
    isConnecting = true
    defer { isConnecting = false }
    let token = token.trimmingCharacters(in: .whitespacesAndNewlines)
    let client = GitHubClient(token: token, session: session)
    let fetchedAt = Date.now
    async let pulls = client.mergedPullRequests(
      from: Activity.historyInterval(endingAt: fetchedAt).start, through: fetchedAt)
    let organizations = knownOrganizations
    async let hidden = Self.hiddenOrganizations(from: client, known: organizations)
    let profile = try await client.profile()
    if let existing = connections.first(where: { $0.id == id }), existing.profile.id != profile.id {
      throw ConnectionError.wrongAccount(existing.profile.login)
    }
    let connectionID =
      id ?? connections.first { $0.profile.id == profile.id }?.id ?? UUID()
    let snapshot = GitHubSnapshot(
      repositories: connections.first { $0.id == connectionID }?.snapshot.repositories ?? [],
      pullRequests: try await pulls, fetchedAt: fetchedAt)
    try Task.checkCancellation()
    try credentials.save(token, for: connectionID)
    if let index = connections.firstIndex(where: { $0.id == connectionID }) {
      connections[index].profile = profile
      connections[index].snapshot = snapshot
    } else {
      connections.append(
        AccountConnection(
          id: connectionID, label: profile.login,
          profile: profile,
          scope: remoteSettings?.scopes[profile.id]
            ?? .active(in: snapshot.pullRequests, login: profile.login),
          snapshot: snapshot
        ))
    }
    connectionErrors[connectionID] = nil
    if let hidden = await hidden { hiddenOrganizations[connectionID] = hidden }
    now = .now
    persist()
    Task { await refreshRepositories() }
  }

  func remove(_ id: UUID) throws {
    if !isPreview { try credentials.delete(for: id) }
    connections.removeAll { $0.id == id }
    connectionErrors[id] = nil
    hiddenOrganizations[id] = nil
    if connections.isEmpty { onboarding = .connect }
    persist()
  }

  func refresh() async {
    now = .now
    guard !isPreview, !isRefreshing, !isConnecting, !connections.isEmpty else { return }
    isRefreshing = true
    defer { isRefreshing = false }
    let started = Date.now
    let organizations = knownOrganizations
    let results = await fetch { client, account in
      let interval = account.snapshot.refreshInterval(endingAt: started)
      async let hidden = Self.hiddenOrganizations(from: client, known: organizations)
      let pulls = try await client.mergedPullRequests(from: interval.start, through: interval.end)
      let known = Set(account.snapshot.pullRequests.map(\.id))
      let arrived = pulls.filter { !known.contains($0.id) }.map(\.repository)
      let icons = await Self.icons(of: arrived, from: client)
      return (interval, pulls, icons, await hidden)
    }
    for (id, result) in results {
      guard let index = connections.firstIndex(where: { $0.id == id }),
        connections[index].snapshot.fetchedAt <= started
      else { continue }
      switch result {
      case .success(let (interval, pulls, fetched, hidden)):
        for (repository, icon) in fetched { icons[repository] = icon.flatMap(NSImage.init(data:)) }
        if let hidden { hiddenOrganizations[id] = hidden }
        let known = Set(merged.map(\.id))
        let hasFetched = connections[index].snapshot.hasFetched
        connections[index].snapshot.record(pulls, mergedIn: interval)
        if hasFetched { land(Set(merged.map(\.id)).subtracting(known), since: started) }
        connectionErrors[id] = nil
      case .failure(is CancellationError): return
      case .failure(let error): connectionErrors[id] = error
      }
    }
    persist()
  }

  nonisolated private static func icons(
    of repositories: [Repository], from client: GitHubClient
  ) async -> [String: Data?] {
    var icons: [String: Data?] = [:]
    for repository in Dictionary(repositories.map { ($0.id, $0) }, uniquingKeysWith: { $1 }).values
    {
      do {
        icons[repository.id] = .some(try await client.icon(of: repository))
      } catch {
        Logger.merges.error(
          "Icon for \(repository.nameWithOwner, privacy: .public) failed: \(error.localizedDescription, privacy: .public)"
        )
      }
    }
    return icons
  }

  func refreshRepositories() async {
    guard !isPreview else { return }
    var changed = false
    for (id, result) in await fetch({ client, _ in try await client.repositories() }) {
      guard let index = connections.firstIndex(where: { $0.id == id }) else { continue }
      switch result {
      case .success(let repositories) where repositories != connections[index].snapshot.repositories:
        connections[index].snapshot.repositories = repositories
        changed = true
      case .success: continue
      case .failure(is CancellationError): return
      case .failure(let error): connectionErrors[id] = error
      }
    }
    if changed { persist() }
  }

  private func fetch<Value: Sendable>(
    _ request: @escaping @Sendable (GitHubClient, AccountConnection) async throws -> Value
  ) async -> [(UUID, Result<Value, any Error>)] {
    let session = session
    let accounts = connections.map { account in
      (account, Result { try credentials.read(for: account.id) })
    }
    return await withTaskGroup(of: (UUID, Result<Value, any Error>).self) { group in
      for (account, token) in accounts {
        group.addTask {
          do {
            let client = GitHubClient(token: try token.get(), session: session)
            return (account.id, .success(try await request(client, account)))
          } catch {
            return (account.id, .failure(error))
          }
        }
      }
      var results: [(UUID, Result<Value, any Error>)] = []
      for await result in group { results.append(result) }
      return results
    }
  }

  private func land(_ arrived: Set<String>, since started: Date) {
    guard !arrived.isEmpty else { return }
    guard isFocused else {
      held = Landing(arrived.union(held?.pullRequests ?? []), joining: held, since: started)
      Logger.merges.log("Holding \(arrived.count) merges for the banner")
      return
    }
    Logger.merges.log("Slamming \(arrived.count) merges in the window")
    slam(Landing(arrived, joining: landing, since: started))
  }

  private func slam(_ landing: Landing) {
    self.landing = landing
    Task {
      try? await Task.sleep(for: .seconds(max(0, landing.reveal.timeIntervalSinceNow)))
      now = .now
    }
  }

  func setFocused(_ focused: Bool) {
    isFocused = focused
    Logger.merges.log("Window focused: \(focused)")
    if focused { releaseBanner() }
  }

  func releaseBanner() {
    guard let held else { return }
    Logger.merges.log("Releasing banner")
    let date = Date.now
    self.held = nil
    landing = Landing(pullRequests: held.pullRequests, date: date, reveal: date)
    now = date
  }

  func startRefreshing() {
    guard refreshTask == nil, !isPreview else { return }
    refreshTask = Task { await runRefreshLoop() }
  }

  private func runRefreshLoop() async {
    await refresh()
    while !Task.isCancelled {
      do { try await Task.sleep(for: .seconds(60)) } catch { return }
      await refresh()
    }
  }

  private func reconcileOrganizations() {
    organizationPreferences = organizationPreferences.normalized
    for organization in organizations where workspaceSettings[.organization(organization)] == nil {
      workspaceSettings.organizations[OrganizationPreferences.key(organization)] = Workspace(
        colour: workspaceSettings.unusedColour)
    }
  }

  func syncSettings() async {
    guard !isPreview else { return }
    syncPending = true
    let task =
      syncTask
      ?? Task {
        while syncPending {
          syncPending = false
          await exchangeSettings()
        }
        syncTask = nil
      }
    syncTask = task
    await task.value
  }

  private var remoteSettings: SyncedSettings? {
    synced.flatMap { try? SyncedSettings($0.gist) }
  }

  private func localSettings(keeping scopes: [String: RepositoryScope]) -> SyncedSettings {
    SyncedSettings(
      workspaces: workspaceSettings, organizations: organizationPreferences,
      scopes: scopes.merging(connections.map { ($0.profile.id, $0.scope) }) { $1 })
  }

  private func exchangeSettings() async {
    guard syncsSettings, let primary = connections.first else {
      syncNotice = nil
      return
    }
    guard let token = try? credentials.read(for: primary.id) else { return }
    let client = GitHubClient(token: token, session: session)
    let known = synced?.account == primary.id ? synced?.gist : nil
    let base = known.flatMap { try? SyncedSettings($0) }
    do {
      let gist = try await settingsGist(client, known: known, keeping: base?.scopes ?? [:])
      guard syncsSettings, connections.first?.id == primary.id else { return }
      let remote = try? SyncedSettings(gist)
      let current = localSettings(keeping: base?.scopes ?? [:])
      if let remote { apply(current.merging(remote, since: base ?? current)) }
      synced = SyncedGist(account: primary.id, gist: gist)
      let local = localSettings(keeping: remote?.scopes ?? [:])
      if local != remote {
        let updated = try await client.updateGist(
          gist.id, file: SyncedSettings.file, content: try local.content())
        synced = SyncedGist(account: primary.id, gist: updated)
      }
      syncNotice = nil
      save()
    } catch {
      syncNotice = Notice(
        id: "sync", title: String(localized: "Settings couldn't sync with GitHub"),
        detail: error.localizedDescription, signIn: Self.needsSignIn(error) ? primary.id : nil)
    }
  }

  private func settingsGist(
    _ client: GitHubClient, known: Gist?, keeping scopes: [String: RepositoryScope]
  ) async throws -> Gist {
    if let known {
      do {
        return try await client.gist(known.id, file: SyncedSettings.file, ifNoneMatch: known.etag)
          ?? known
      } catch GitHubError.http(404), GitHubError.invalidResponse {}
    }
    if let found = try await client.gist(
      named: SyncedSettings.file, description: SyncedSettings.description)
    {
      return found
    }
    do {
      return try await client.createGist(
        file: SyncedSettings.file, content: try localSettings(keeping: scopes).content(),
        description: SyncedSettings.description)
    } catch GitHubError.http(404), GitHubError.forbidden {
      throw SyncError.gistAccess
    }
  }

  private func apply(_ settings: SyncedSettings) {
    workspaceSettings = settings.workspaces
    organizationPreferences = settings.organizations
    for index in connections.indices {
      if let scope = settings.scopes[connections[index].profile.id] {
        connections[index].scope = scope
      }
    }
    reconcileOrganizations()
  }

  private func persist() {
    save()
    Task { await syncSettings() }
  }

  private func save() {
    guard !isPreview else { return }
    reconcileOrganizations()
    do {
      let directory = stateURL.deletingLastPathComponent()
      try FileManager.default.createDirectory(
        at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
      let state = SavedState(
        onboarding: onboarding, workspaces: workspaceSettings, connections: connections,
        organizations: organizationPreferences, synced: synced, syncsSettings: syncsSettings)
      try JSONEncoder().encode(state).write(to: stateURL, options: .atomic)
      try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: stateURL.path)
      storageNotice = nil
    } catch {
      storageNotice = Notice(
        id: "storage", title: "Changes couldn't be saved", detail: error.localizedDescription)
    }
  }
}

private enum SyncError: LocalizedError {
  case gistAccess
  var errorDescription: String? {
    String(
      localized:
        "Hammertime needs gist access to keep your settings in step across your Macs."
    )
  }
}

private enum ConnectionError: LocalizedError {
  case wrongAccount(String)
  case busy
  var errorDescription: String? {
    switch self {
    case .busy:
      String(
        localized:
          "Another GitHub connection is loading. Wait for it to finish, then try again."
      )
    case .wrongAccount(let login):
      String(
        localized:
          "You signed in to a different account. Reconnect @\(login), or add it as a new connection.")
    }
  }
}
