import Foundation

extension String {
  init(inflecting value: String.LocalizationValue) {
    self.init(AttributedString(localized: value).characters)
  }
}
