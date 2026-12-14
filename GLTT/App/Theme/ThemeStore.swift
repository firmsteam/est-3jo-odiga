import Foundation

/// 앱에서 선택할 수 있는 시스템·라이트·다크 테마다.
enum AppTheme: String, CaseIterable {
  case system
  case light
  case dark
}

/// 테마 선택을 기기에 보관하고 앱을 다시 열 때 복원한다.
struct ThemeStore {
  private static let themeKey = "appTheme"

  private let defaults: UserDefaults

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
  }

  /// 이전 선택값이 없거나 지원하지 않는 값이면 시스템 테마를 사용한다.
  var theme: AppTheme {
    get {
      self.defaults.string(forKey: Self.themeKey).flatMap(AppTheme.init(rawValue:)) ?? .system
    }
    nonmutating set {
      self.defaults.set(newValue.rawValue, forKey: Self.themeKey)
    }
  }
}

