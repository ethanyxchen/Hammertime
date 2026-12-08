import AppKit
import GitHubMaxxerCore
import HammertimeUI
import SwiftUI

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
      .padding(Spacing.xxLarge)
      if step > .connect {
        Divider()
        footer(step).padding(.horizontal, Spacing.xLarge).padding(.vertical, Spacing.large)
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
      .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
      .disabled(model.onboarding == nil)
    }
  }
}

private struct StepHeader: View {
  let title: String
  let detail: String

  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.xSmall) {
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
    VStack(spacing: Spacing.xLarge) {
      Image(nsImage: Bundle.main.image(forResource: "Hammer")!)
        .resizable()
        .frame(width: 96, height: 96)
        .accessibilityHidden(true)
      VStack(spacing: Spacing.small) {
        Text("Hammertime")
          .font(.largeTitle.weight(.semibold))
        Text("Count the pull requests you merge.")
          .foregroundStyle(.secondary)
      }
      ConnectionDetails(connector: connector, alignment: .center) {
        Text("Connects the account GitHub CLI is signed in to. Credentials stay in Keychain.")
          .foregroundStyle(.secondary)
      }
      .frame(maxWidth: 520)
      VStack(spacing: Spacing.medium) {
        Button("Connect GitHub") {
          connector.connect(model, replacing: nil, done: model.advanceOnboarding)
        }
        .buttonStyle(.borderedProminent).controlSize(.large).keyboardShortcut(.defaultAction)
        .disabled(!connector.canConnect)
        ConnectionProgress(connector: connector)
      }
    }
    .multilineTextAlignment(.center)
  }
}

private struct Counting: View {
  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.large) {
      StepHeader(
        title: String(localized: "What counts"),
        detail: String(
          localized:
            "Hammertime picked the accounts you've merged into recently. Change what counts, and how, anytime in Settings."
        )
      )
      HStack(alignment: .top, spacing: Spacing.xLarge) {
        RepositoriesView(search: "").listStyle(.bordered)
        CountingStyle().frame(width: 320)
      }
    }
  }
}

private struct CountingStyle: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    Form {
      Section {
        Toggle(
          "Sync settings across Macs with a private gist",
          isOn: Binding(get: { model.syncsSettings }, set: { model.setSyncsSettings($0) }))
      }
      Section {
        Picker(
          "How to count",
          selection: Binding(get: { model.countsOnly }, set: { model.setCountsOnly($0) })
        ) {
          Text("Counts").tag(true)
          Text("Targets").tag(false)
        }
        .pickerStyle(.radioGroup)
      } footer: {
        Text(
          model.countsOnly
            ? "Just the number of PRs you merge." : "A daily goal, with weekly and monthly totals."
        )
        .foregroundStyle(.secondary)
      }
      if !model.countsOnly {
        Section("Daily targets") { TargetRows() }
      }
    }
    .formStyle(.grouped)
  }
}

private struct MenuBarIntroduction: View {
  @Environment(AppModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Binding var opensAtLogin: Bool
  @State private var anchor = ScreenAnchor.Reference()
  @State private var isFlying = false

  var body: some View {
    let today = model.progress(for: .day)
    let capsule = MenuBarCapsule(
      count: model.countsOnly ? "\(today.count)" : "\(today.count)/\(today.target)")
    VStack(spacing: Spacing.xLarge) {
      VStack(spacing: Spacing.small) {
        Image(systemName: "arrow.up").font(.title2).foregroundStyle(.secondary)
          .accessibilityHidden(true)
        capsule
          .background(ScreenAnchor(reference: anchor))
          .opacity(isFlying ? 0 : 1)
          .onTapGesture { fly(capsule) }
          .accessibilityHidden(true)
      }
      VStack(spacing: Spacing.small) {
        Text("Hammertime lives in your menu bar").font(.title2.weight(.semibold))
        Text(
          "Look up for today's count. Click it for recent merges, or to open this window again, since Hammertime has no Dock icon."
        )
        .foregroundStyle(.secondary).multilineTextAlignment(.center)
        .frame(maxWidth: 440)
      }
      Toggle("Open at login", isOn: $opensAtLogin).toggleStyle(.checkbox)
    }
    .task {
      guard (try? await Task.sleep(for: .seconds(0.6))) != nil else { return }
      fly(capsule)
    }
  }

  private func fly(_ capsule: MenuBarCapsule) {
    guard !reduceMotion, !isFlying, let origin = anchor.frame, let screen = anchor.screen,
      let destination = MenuBarFlight.destination(on: screen)
    else { return }
    MenuBarFlight.launch(capsule, from: origin, to: destination)
    isFlying = true
    Task {
      try? await Task.sleep(for: .seconds(MenuBarFlight.duration + MenuBarFlight.landing))
      withAnimation { isFlying = false }
    }
  }
}

private struct MenuBarCapsule: View {
  let count: String

  var body: some View {
    HStack(spacing: Spacing.xSmall) {
      Image(nsImage: .mark)
      Text(count).monospacedDigit()
    }
    .padding(.horizontal, Spacing.small).padding(.vertical, Spacing.xSmall)
    .background(.quaternary, in: .capsule)
  }
}
