import AppKit
import GitHubMaxxerCore
import SwiftUI
import UserNotifications

struct OnboardingView: View {
  @Environment(AppModel.self) private var model
  @State private var opensAtLogin = true

  var body: some View {
    let step = model.onboarding ?? .menuBar
    VStack(spacing: 0) {
      Group {
        switch step {
        case .connect: Welcome()
        case .counting: Counting()
        case .menuBar: MenuBarIntroduction(opensAtLogin: $opensAtLogin)
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .padding(40)
      if step > .connect {
        Divider()
        footer(step).padding(.horizontal, 24).padding(.vertical, 16)
      }
    }
  }

  private func footer(_ step: OnboardingStep) -> some View {
    HStack {
      Button("Back", action: model.returnOnboarding)
        .opacity(step > .counting ? 1 : 0).disabled(step <= .counting)
      Spacer()
      Button(step == .menuBar ? "Finish" : "Continue") {
        if step == .menuBar, !model.isPreview, opensAtLogin != LoginItem.isEnabled {
          LoginItem.setEnabled(opensAtLogin)
        }
        model.advanceOnboarding()
      }
      .buttonStyle(.prominent).keyboardShortcut(.defaultAction)
      .disabled(model.onboarding == nil)
    }
  }
}

private struct StepHeader: View {
  let title: String
  let detail: String

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(title).font(.title2.weight(.semibold))
      Text(detail).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

private struct Welcome: View {
  @Environment(AppModel.self) private var model
  @State private var connector = Connector()

  var body: some View {
    VStack(spacing: 22) {
      Image(nsImage: Bundle.main.image(forResource: "Hammer")!)
        .resizable()
        .frame(width: 96, height: 96)
      VStack(spacing: 9) {
        Text("Keep track of what you merge")
          .font(.system(size: 26, weight: .semibold))
        Text("Count the pull requests you merge, across personal and work repositories.")
          .foregroundStyle(.secondary)
      }
      ConnectionDetails(connector: connector, alignment: .center) {
        Text("Connects the account GitHub CLI is signed in to. Credentials stay in Keychain.")
          .font(.callout).foregroundStyle(.secondary)
      }
      .frame(maxWidth: 520)
      VStack(spacing: 12) {
        Button("Connect GitHub") {
          connector.connect(model, replacing: nil, done: model.advanceOnboarding)
        }
        .buttonStyle(.prominent).controlSize(.large).keyboardShortcut(.defaultAction)
        .disabled(!connector.canConnect)
        ConnectionProgress(connector: connector)
      }
    }
    .multilineTextAlignment(.center)
  }
}

private struct Counting: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 20) {
      StepHeader(
        title: "What counts",
        detail:
          "Hammertime picked the accounts you've merged into recently. Change what counts, and how, anytime in Settings."
      )
      HStack(alignment: .top, spacing: 24) {
        RepositoriesView(search: "")
          .scrollContentBackground(.hidden)
          .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 10))
        ScrollView {
          CountingStyle()
        }
        .scrollIndicators(.never)
        .frame(width: 300)
      }
    }
  }
}

private struct CountingStyle: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("How to count").font(.headline)
      StyleCard(
        title: "Counts", detail: "Just the number of PRs you merge.",
        symbol: "number", isSelected: model.countsOnly
      ) { model.setCountsOnly(true) }
      StyleCard(
        title: "Targets", detail: "A daily goal, with weekly and monthly totals.",
        symbol: "target", isSelected: !model.countsOnly
      ) { model.setCountsOnly(false) }
      if !model.countsOnly {
        SettingsSection("Daily targets") {
          ForEach(model.workspaces, id: \.self) { TargetRow(workspace: $0) }
          LabeledContent(ActivityFilter.all.title) {
            let total = model.goals(for: .all)
            Text("\(total.daily) a day · \(total.weekly) a week · \(total.monthly) a month")
              .monospacedDigit()
          }
        }
        .padding(.top, 8)
      }
    }
  }
}

private struct StyleCard: View {
  let title: String
  let detail: String
  let symbol: String
  let isSelected: Bool
  let select: () -> Void

  var body: some View {
    Button(action: select) {
      VStack(alignment: .leading, spacing: 8) {
        Image(systemName: symbol).font(.title2)
          .foregroundStyle(isSelected ? Palette.reached : .secondary)
        Text(title).font(.headline)
        Text(detail).font(.callout).foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      .padding(16)
      .frame(maxWidth: .infinity, alignment: .topLeading)
      .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 10))
      .overlay(
        RoundedRectangle(cornerRadius: 10)
          .strokeBorder(isSelected ? Palette.reached : .clear, lineWidth: 2))
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }
}

private struct MenuBarIntroduction: View {
  @Environment(AppModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.appearsActive) private var appearsActive
  @Binding var opensAtLogin: Bool
  @State private var notifies = false
  @State private var anchor = ScreenAnchor.Reference()
  @State private var isFlying = false

  var body: some View {
    let today = model.progress(for: .day)
    let capsule = MenuBarCapsule(
      count: model.countsOnly ? "\(today.count)" : "\(today.count)/\(today.target)")
    VStack(spacing: 22) {
      VStack(spacing: 10) {
        Image(systemName: "arrow.up").font(.title2).foregroundStyle(.secondary)
        capsule
          .background(ScreenAnchor(reference: anchor))
          .opacity(isFlying ? 0 : 1)
          .onTapGesture { fly(capsule) }
          .accessibilityHidden(true)
      }
      VStack(spacing: 9) {
        Text("Hammertime lives in your menu bar").font(.title2.weight(.semibold))
        Text(
          "Look up for today's count. Click it for recent merges, or to open this window again,\nsince Hammertime has no Dock icon."
        )
        .foregroundStyle(.secondary).multilineTextAlignment(.center).lineSpacing(4)
      }
      SettingsSection("Background") {
        SettingsToggle("Open at login", isOn: $opensAtLogin)
        SettingsToggle(
          "Notify me when an account needs attention",
          isOn: Binding(get: { notifies }, set: requestNotifications)
        )
        .disabled(notifies)
        SettingsToggle(
          "Sync settings across Macs with a private gist",
          isOn: Binding(get: { model.syncsSettings }, set: { model.setSyncsSettings($0) }))
      }
      .frame(maxWidth: 440)
      .padding(.top, 10)
    }
    .task {
      try? await Task.sleep(for: .seconds(0.6))
      fly(capsule)
    }
    .task(id: appearsActive) {
      notifies =
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        == .authorized
    }
  }

  private func requestNotifications(_ on: Bool) {
    guard on else { return }
    Task {
      notifies =
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [
          .alert, .sound,
        ])) == true
    }
  }

  private func fly(_ capsule: MenuBarCapsule) {
    guard !reduceMotion, !isFlying, let origin = anchor.frame,
      let destination = MenuBarFlight.destination
    else { return }
    MenuBarFlight.launch(capsule, from: origin, to: destination)
    isFlying = true
    Task {
      try? await Task.sleep(for: .seconds(MenuBarFlight.duration + MenuBarFlight.landing))
      withAnimation(.easeIn(duration: 0.4)) { isFlying = false }
    }
  }
}

private struct MenuBarCapsule: View {
  let count: String

  var body: some View {
    HStack(spacing: 5) {
      Image(nsImage: .mark)
      Text(count).monospacedDigit()
    }
    .padding(.horizontal, 10).padding(.vertical, 5)
    .background(.quaternary, in: .capsule)
  }
}
