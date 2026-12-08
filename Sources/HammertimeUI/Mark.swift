import AppKit
import SwiftUI

extension Image {
  public static let mark = Image("Mark", bundle: .module)
}

extension NSImage {
  @MainActor public static let mark = Bundle.module.image(forResource: "Mark")!
    .withSymbolConfiguration(NSImage.SymbolConfiguration(textStyle: .body, scale: .large))!

  @MainActor public static let attentionMark: NSImage = {
    let image = NSImage(size: mark.size, flipped: false) { bounds in
      mark.draw(in: bounds)
      let diameter = bounds.height / 3
      let dot = NSRect(
        x: bounds.maxX - diameter, y: bounds.maxY - diameter, width: diameter, height: diameter)
      NSGraphicsContext.current?.compositingOperation = .clear
      NSBezierPath(ovalIn: dot.insetBy(dx: -diameter / 4, dy: -diameter / 4)).fill()
      NSGraphicsContext.current?.compositingOperation = .sourceOver
      NSColor.labelColor.setFill()
      NSBezierPath(ovalIn: dot).fill()
      return true
    }
    image.isTemplate = true
    return image
  }()
}

#Preview("Mark") {
  AppearancePreview {
    HStack(spacing: Spacing.large) {
      Image.mark
      Image(nsImage: .attentionMark)
      Image.mark.font(.largeTitle)
    }
  }
}
