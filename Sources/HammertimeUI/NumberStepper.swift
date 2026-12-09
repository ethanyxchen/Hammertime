import SwiftUI

public struct NumberStepper: View {
  let label: LocalizedStringKey
  let value: Int
  let range: ClosedRange<Int>
  let set: @MainActor (Int) -> Void
  @State private var text = ""
  @FocusState private var isFocused: Bool

  public init(
    _ label: LocalizedStringKey, value: Int, in range: ClosedRange<Int>,
    set: @escaping @MainActor (Int) -> Void
  ) {
    self.label = label
    self.value = value
    self.range = range
    self.set = set
  }

  public var body: some View {
    HStack(spacing: Spacing.xSmall) {
      TextField(label, text: $text)
        .labelsHidden().textFieldStyle(.roundedBorder)
        .multilineTextAlignment(.trailing).monospacedDigit().frame(width: 56)
        .focused($isFocused)
        .onSubmit(commit)
        .onChange(of: isFocused) { _, focused in
          if !focused { commit() }
        }
        .onChange(of: value, initial: true) { text = String(value) }
        .onDisappear(perform: commit)
      Stepper(label, value: Binding(get: { value }, set: set), in: range).labelsHidden()
    }
  }

  private func commit() {
    if let typed = Int(text.trimmingCharacters(in: .whitespaces)) {
      let clamped = min(range.upperBound, max(range.lowerBound, typed))
      if clamped != value { set(clamped) }
    }
    text = String(value)
  }
}
