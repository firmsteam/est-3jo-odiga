import UIKit

extension UIButton {
  /// 활성 상태와 비활성 상태 모두 공용 색상을 사용하고, 누를 때는 기본 강조 효과를 유지한다.
  func applyRecommendationStyle() {
    self.configurationUpdateHandler = { button in
      guard var configuration = button.configuration else { return }
      configuration.baseBackgroundColor = button.isEnabled ? .brandPrimary : .backgroundDisabled
      configuration.baseForegroundColor = button.isEnabled ? .textOnBrandMuted : .textSecondary
      if !button.isEnabled {
        configuration.background.backgroundColorTransformer = UIConfigurationColorTransformer {
          _ in .backgroundDisabled
        }
        configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer {
          attributes in
          var result = attributes
          result.foregroundColor = .textSecondary
          return result
        }
      } else {
        configuration.background.backgroundColorTransformer = nil
        configuration.titleTextAttributesTransformer = nil
      }
      button.configuration = configuration
    }
    self.setNeedsUpdateConfiguration()
  }
}
