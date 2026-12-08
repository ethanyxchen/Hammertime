import GitHubMaxxerCore
import HammertimeUI
import SwiftUI

@MainActor @Observable
final class Connector {
  private(set) var error: String?
  private(set) var cliMissing = false
  private var task: Task<Void, Never>?

  var isConnecting: Bool { task != nil }
  var canConnect: Bool { task == nil && !cliMissing }

  func findCLI() async {
    cliMissing = await GitHubCLI.executable() == nil
  }

  func connect(_ model: AppModel, replacing id: UUID?, done: @escaping () -> Void) {
    error = nil
    task = Task {
      do {
        let token = try await GitHubCLI.token()
        try Task.checkCancellation()
        try await model.connect(token: token, replacing: id)
        done()
      } catch is CancellationError {
      } catch {
        if !Task.isCancelled { self.error = error.localizedDescription }
      }
      task = nil
    }
  }

  func cancel() {
    task?.cancel()
  }
}

struct ConnectionDetails<Explanation: View>: View {
  let connector: Connector
  var alignment = HorizontalAlignment.leading
  @ViewBuilder let explanation: Explanation
  private let appBecameActive = NotificationCenter.default.publisher(
    for: NSApplication.didBecomeActiveNotification)

  var body: some View {
    VStack(alignment: alignment, spacing: Spacing.large) {
      if connector.cliMissing {
        GroupBox {
          VStack(alignment: .leading, spacing: Spacing.small) {
            Text("Install GitHub CLI and sign in, then connect.").font(.headline)
            Text(verbatim: "brew install gh\ngh auth login")
              .font(.callout.monospaced()).textSelection(.enabled)
          }
          .padding(Spacing.small).frame(maxWidth: .infinity, alignment: .leading)
        }
      } else {
        explanation
      }
      if let error = connector.error {
        Label(
          "\(error) Check that GitHub CLI is signed in with gh auth status, then try again.",
          systemImage: "exclamationmark.circle")
          .foregroundStyle(.red).font(.callout)
          .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
      }
    }
    .task { await connector.findCLI() }
    .onReceive(appBecameActive) { _ in Task { await connector.findCLI() } }
    .onDisappear(perform: connector.cancel)
  }
}

struct ConnectionProgress: View {
  let connector: Connector

  var body: some View {
    HStack {
      ProgressView().controlSize(.small)
      Text("Loading your GitHub activity…").font(.caption).foregroundStyle(.secondary)
    }
    .opacity(connector.isConnecting ? 1 : 0)
  }
}

struct ConnectionDraft: Identifiable {
  let id = UUID()
  var existing: AccountConnection?
  var signsIn = false
}

extension View {
  func connectionSheet(_ draft: Binding<ConnectionDraft?>) -> some View {
    modifier(ConnectionSheet(draft: draft))
  }
}

private struct ConnectionSheet: ViewModifier {
  @Environment(AppModel.self) private var model
  @Binding var draft: ConnectionDraft?

  func body(content: Content) -> some View {
    content.sheet(item: $draft) { draft in
      Group {
        if draft.signsIn, let connection = draft.existing {
          SignInSheet(connection: connection)
        } else {
          ConnectionForm(existing: draft.existing) { self.draft = nil }
        }
      }
      .environment(model)
    }
  }
}

struct ConnectionForm: View {
  @Environment(AppModel.self) private var model
  let existing: AccountConnection?
  let close: () -> Void
  @State private var connector = Connector()

  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.large) {
      HStack(spacing: Spacing.medium) {
        Image(systemName: "person.crop.circle.badge.checkmark")
          .font(.largeTitle.weight(.light)).foregroundStyle(.secondary)
        VStack(alignment: .leading, spacing: Spacing.xSmall) {
          Text(existing.map { "Reconnect @\($0.profile.login)" } ?? "Connect GitHub")
            .font(.title2.weight(.semibold))
          Text("Personal projects, work repositories, or both.")
            .foregroundStyle(.secondary).font(.callout)
        }
      }
      ConnectionDetails(connector: connector) {
        Text(
          "Hammertime will link the GitHub account that GitHub CLI is signed in to, with the same permissions. To link a different account, run gh auth login first."
        )
        .font(.callout).foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
        Label("Credentials stay in Keychain.", systemImage: "lock")
          .font(.caption).foregroundStyle(.secondary)
      }
      Divider()
      HStack {
        ConnectionProgress(connector: connector)
        Spacer()
        Button("Cancel") {
          connector.cancel()
          close()
        }
        .keyboardShortcut(.cancelAction)
        Button("Connect") { connector.connect(model, replacing: existing?.id, done: close) }
          .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
          .disabled(!connector.canConnect)
      }
    }
    .padding(Spacing.xLarge).frame(width: 510)
    .interactiveDismissDisabled(connector.isConnecting)
  }
}
