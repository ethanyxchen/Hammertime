import Foundation

extension String {
  init(inflecting value: String.LocalizationValue) {
    self.init(AttributedString(localized: value).characters)
  }
}

func pullCount(_ count: Int) -> String {
  count == 1 ? String(localized: "1 PR") : String(localized: "\(count) PRs")
}
