import SwiftUI

public struct Lamp: View {
  private static let diameter: CGFloat = 7
  private static let glow: CGFloat = 3
  let isOn: Bool

  public init(isOn: Bool) { self.isOn = isOn }

  public var body: some View {
    Circle()
      .fill(isOn ? Color.goalReached : .unfilled)
      .frame(width: Self.diameter, height: Self.diameter)
      .shadow(color: isOn ? .goalReached : .clear, radius: Self.glow)
      .accessibilityHidden(true)
  }
}

public struct ColourChip: View {
  private static let side: CGFloat = 8
  let color: Color

  public init(_ color: Color) { self.color = color }

  public var body: some View {
    RoundedRectangle(cornerRadius: Radius.small).fill(color)
      .frame(width: Self.side, height: Self.side)
      .accessibilityHidden(true)
  }
}

public struct LineChanges: View {
  private static let blocks = 5
  let additions: Int
  let deletions: Int
  let showsBar: Bool

  public init(additions: Int, deletions: Int, showsBar: Bool = true) {
    self.additions = additions
    self.deletions = deletions
    self.showsBar = showsBar
  }

  public var body: some View {
    HStack(spacing: Spacing.small) {
      HStack(spacing: Spacing.xSmall) {
        Text("+\(additions.formatted())").foregroundStyle(Color.linesAdded)
        Text("−\(deletions.formatted())").foregroundStyle(Color.linesDeleted)
      }
      if showsBar {
        HStack(spacing: Spacing.xxSmall) {
          ForEach(0..<Self.blocks, id: \.self) { ColourChip(fill($0)) }
        }
      }
    }
    .font(.subheadline.weight(.medium).monospacedDigit())
    .fixedSize()
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(additions) lines added, \(deletions) removed")
  }

  public func fill(_ index: Int) -> Color {
    let total = additions + deletions
    guard total > 0 else { return .unfilled }
    let filled = min(Self.blocks, Int((log10(Double(total) + 1) * 1.5).rounded(.up)))
    let added = Int((Double(filled * additions) / Double(total)).rounded())
    if index < added { return .linesAdded }
    return index < filled ? .linesDeleted : .unfilled
  }
}

#Preview("Indicators") {
  AppearancePreview {
    VStack(alignment: .leading, spacing: Spacing.medium) {
      HStack { Lamp(isOn: true); Lamp(isOn: false) }
      LineChanges(additions: 1_240, deletions: 388)
      LineChanges(additions: 12, deletions: 604, showsBar: false)
    }
  }
}
