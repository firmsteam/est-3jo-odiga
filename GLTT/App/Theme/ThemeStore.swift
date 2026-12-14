import Foundation

enum AppTheme: String, CaseIterable {
  case system
  case light
  case dark
}

struct ThemeStore {
  private static let themeKey = "appTheme"

  private let defaults: UserDefaults

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
  }

  var theme: AppTheme {
    get {
      self.defaults.string(forKey: Self.themeKey).flatMap(AppTheme.init(rawValue:)) ?? .system
    }
    nonmutating set {
      self.defaults.set(newValue.rawValue, forKey: Self.themeKey)
    }
  }
}

