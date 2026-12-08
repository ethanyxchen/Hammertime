import AppKit
import SwiftUI

extension Color {
  public static let goalReached = Color("GoalReached", bundle: .module)
  public static let goalExceeded = Color("GoalExceeded", bundle: .module)
  public static let merged = Color("Merged", bundle: .module)
  public static let linesAdded = Color("LinesAdded", bundle: .module)
  public static let linesDeleted = Color("LinesDeleted", bundle: .module)
  public static let glassEdge = Color("GlassEdge", bundle: .module)
  public static let unfilled = Color(nsColor: .quaternaryLabelColor)
  public static let shine = Color(nsColor: .highlightColor)
  public static let shade = Color(nsColor: .shadowColor)
  public static let heatRamp = [
    unfilled, goalReached.opacity(0.35), goalReached.opacity(0.65), goalReached, goalExceeded,
  ]
}

public enum Swatch: String, CaseIterable, Codable, Identifiable, Sendable {
  case terracotta, ochre, plum, slate, rosewood, umber

  public var id: String { rawValue }

  public var title: String {
    switch self {
    case .terracotta: String(localized: "Terracotta")
    case .ochre: String(localized: "Ochre")
    case .plum: String(localized: "Plum")
    case .slate: String(localized: "Slate")
    case .rosewood: String(localized: "Rosewood")
    case .umber: String(localized: "Umber")
    }
  }

  public var color: Color { Color(rawValue.capitalized, bundle: .module) }
}

#Preview("Colours") {
  AppearancePreview {
    VStack(alignment: .leading, spacing: Spacing.small) {
      ForEach(Swatch.allCases) { swatch in
        Label(swatch.title, systemImage: "circle.fill").tint(swatch.color)
      }
      HStack(spacing: Spacing.xSmall) {
        ForEach(Color.heatRamp.indices, id: \.self) { ColourChip(Color.heatRamp[$0]) }
        ColourChip(.merged)
        ColourChip(.linesAdded)
        ColourChip(.linesDeleted)
      }
    }
  }
}
