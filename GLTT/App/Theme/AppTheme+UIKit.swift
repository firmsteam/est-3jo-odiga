import UIKit

extension AppTheme {
  /// 저장한 테마를 UIKit 창에 적용할 값으로 바꾼다. 시스템 모드는 기기의 설정을 따른다.
  var interfaceStyle: UIUserInterfaceStyle {
    switch self {
    case .system: .unspecified
    case .light: .light
    case .dark: .dark
    }
  }
}

