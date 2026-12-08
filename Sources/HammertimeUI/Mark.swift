import AppKit
import SwiftUI

extension Image {
  public static let mark = Image("Mark", bundle: .module)
}

extension NSImage {
  private static let menuBarSize = NSSize(width: 18, height: 18)
  private static let menuBarGlyph = NSRect(x: 0.4, y: 2.4, width: 17.2, height: 15.6)

  @MainActor public static let mark: NSImage = {
    let symbol = Bundle.module.image(forResource: "Mark")!
      .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 64, weight: .regular))!
    let glyph = trimmed(symbol.cgImage(forProposedRect: nil, context: nil, hints: nil)!)
    let image = NSImage(size: menuBarSize, flipped: false) { _ in
      NSGraphicsContext.current?.cgContext.draw(glyph, in: menuBarGlyph)
      return true
    }
    image.isTemplate = true
    return image
  }()

  private static func trimmed(_ image: CGImage) -> CGImage {
    let width = image.width
    let height = image.height
    let context = CGContext(
      data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)!
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    let alpha = context.data!.assumingMemoryBound(to: UInt8.self)
    var bounds = CGRect.null
    for row in 0..<height {
      for column in 0..<width where alpha[row * width + column] > 0 {
        bounds = bounds.union(CGRect(x: column, y: row, width: 1, height: 1))
      }
    }
    return image.cropping(to: bounds) ?? image
  }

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
