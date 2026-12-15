import UIKit

extension AppTheme {
  /// 저장한 테마를 UIKit 창에 적용할 값으로 바꾼다.
  /// 시스템 모드는 기기의 설정을 따른다.
  var interfaceStyle: UIUserInterfaceStyle {
    switch self {
    case .system: .unspecified
    case .light: .light
    case .dark: .dark
    }
  }

  var displayName: String {
    switch self {
    case .system: "시스템"
    case .light: "라이트"
    case .dark: "다크"
    }
  }
}

extension ThemeStore {
  /// 테마를 저장하고 현재 창에 즉시 반영한다.
  func apply(_ theme: AppTheme, to window: UIWindow?) {
    self.theme = theme
    window?.overrideUserInterfaceStyle = theme.interfaceStyle
  }
}

