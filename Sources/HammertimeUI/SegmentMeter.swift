import SwiftUI

public struct MeterShare: Identifiable {
  public let id: AnyHashable
  public let title: String
  public let count: Int
  public let target: Int
  public let color: Color

  public init(id: AnyHashable, title: String, count: Int, target: Int, color: Color) {
    self.id = id
    self.title = title
    self.count = count
    self.target = target
    self.color = color
  }
}

public struct SegmentMeter: View {
  public enum Size {
    case regular, small

    var height: CGFloat {
      switch self {
      case .regular: 18
      case .small: 14
      }
    }
  }

  private static let paceMarker = CGSize(width: 8, height: 5)
  let count: Int
  let target: Int
  let isReached: Bool
  let pace: Int?
  let tint: Color
  let shares: [MeterShare]
  let size: Size

  public init(
    count: Int, target: Int, isReached: Bool, pace: Int? = nil, tint: Color = .primary,
    shares: [MeterShare] = [], size: Size = .regular
  ) {
    self.count = count
    self.target = target
    self.isReached = isReached
    self.pace = pace
    self.tint = tint
    self.shares = shares
    self.size = size
  }

  private var scale: Int { max(target, count) }
  private var segments: Int { max(1, min(scale, 60)) }
  private var perSegment: Double { Double(scale) / Double(segments) }

  public var body: some View {
    VStack(alignment: .leading, spacing: Spacing.medium) {
      bar
      if shares.count > 1 { legend }
    }
    .accessibilityHidden(true)
  }

  private var bar: some View {
    HStack(spacing: segments > 30 ? Spacing.xxSmall : Spacing.xSmall) {
      ForEach(0..<segments, id: \.self) { index in
        RoundedRectangle(cornerRadius: Radius.small)
          .fill(color(end: Double(index + 1) * perSegment))
      }
    }
    .frame(height: size.height)
    .overlay {
      if let pace, scale > 0 {
        GeometryReader { geometry in
          Triangle().fill(.primary)
            .frame(width: Self.paceMarker.width, height: Self.paceMarker.height)
            .position(
              x: geometry.size.width * Double(pace) / Double(scale),
              y: geometry.size.height + Spacing.small)
        }
      }
    }
  }

  private var legend: some View {
    LazyVGrid(
      columns: [GridItem(.adaptive(minimum: 140), spacing: Spacing.large, alignment: .leading)],
      alignment: .leading, spacing: Spacing.xSmall
    ) {
      ForEach(shares) { share in
        HStack(spacing: Spacing.xSmall) {
          ColourChip(share.color)
          Text("\(share.title) \(share.count)/\(share.target)").monospacedDigit().lineLimit(1)
        }
        .help("\(share.title): \(share.count) of \(share.target)")
      }
    }
    .font(.caption).foregroundStyle(.secondary)
  }

  public func color(end: Double) -> Color {
    guard Double(count) >= end - 0.001 else { return .unfilled }
    if !shares.isEmpty && !isReached { return shareColor(at: end - perSegment / 2) }
    if end > Double(target) + 0.001 { return .goalExceeded }
    return isReached ? .goalReached : tint
  }

  private func shareColor(at position: Double) -> Color {
    var end = 0.0
    for share in shares {
      end += Double(share.count)
      if position < end { return share.color }
    }
    return .unfilled
  }
}

private struct Triangle: Shape {
  func path(in rect: CGRect) -> Path {
    Path { path in
      path.move(to: CGPoint(x: rect.midX, y: rect.minY))
      path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
      path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
      path.closeSubpath()
    }
  }
}

@MainActor private let previewShares = [
  MeterShare(
    id: "personal", title: "Personal", count: 2, target: 3, color: Swatch.terracotta.color),
  MeterShare(id: "acme", title: "Acme", count: 1, target: 2, color: Swatch.slate.color),
]

#Preview("Meters") {
  AppearancePreview {
    VStack(alignment: .leading, spacing: Spacing.xLarge) {
      SegmentMeter(count: 3, target: 5, isReached: false, shares: previewShares)
      SegmentMeter(count: 6, target: 5, isReached: true)
      SegmentMeter(count: 12, target: 25, isReached: false, pace: 15, size: .small)
    }
  }
}
