import SwiftUI

extension Font {
  public static let counter = Font.system(size: 56, weight: .medium).monospacedDigit()
}

public struct Eyebrow: View {
  private let text: Text

  public init(_ key: LocalizedStringKey) { text = Text(key) }

  public init(_ title: some StringProtocol) { text = Text(title) }

  public var body: some View {
    text.font(.caption.weight(.medium)).textCase(.uppercase).foregroundStyle(.secondary)
  }
}

public struct PageTitle: View {
  private let text: Text

  public init(_ key: LocalizedStringKey) { text = Text(key) }

  public init(_ title: some StringProtocol) { text = Text(title) }

  public var body: some View {
    text.font(.title.bold()).frame(maxWidth: .infinity, alignment: .leading)
      .accessibilityAddTraits(.isHeader)
  }
}

#Preview("Type") {
  AppearancePreview {
    VStack(alignment: .leading, spacing: Spacing.medium) {
      PageTitle("All activity")
      Eyebrow("Today")
      Text("02").font(.counter)
      Image.mark.font(.title)
    }
  }
}
