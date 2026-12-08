import SwiftUI

struct AppearancePreview<Content: View>: View {
  @ViewBuilder let content: Content

  var body: some View {
    HStack(spacing: 0) {
      ForEach([ColorScheme.light, .dark], id: \.self) { scheme in
        content.padding().background(.background).environment(\.colorScheme, scheme)
      }
    }
  }
}
