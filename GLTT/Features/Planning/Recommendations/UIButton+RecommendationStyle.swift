import UIKit

extension UIFont {
  static func recommendationHeading(_ size: CGFloat) -> UIFont {
    UIFont(name: "Jua-Regular", size: size) ?? .boldSystemFont(ofSize: size)
  }

  static func recommendationText(_ size: CGFloat, weight: String = "SemiBold") -> UIFont {
    UIFont(name: "AppleSDGothicNeo-\(weight)", size: size) ?? .systemFont(ofSize: size)
  }
}

extension UIButton {
  func applyRecommendationNextStyle() {
    let title = UILabel()
    title.text = self.configuration?.title
    title.font = .recommendationText(16, weight: "Bold")
    title.translatesAutoresizingMaskIntoConstraints = false
    self.accessibilityLabel = title.text
    self.addSubview(title)
    NSLayoutConstraint.activate([
      title.centerXAnchor.constraint(equalTo: self.centerXAnchor),
      title.centerYAnchor.constraint(equalTo: self.centerYAnchor)
    ])
    self.configurationUpdateHandler = { button in
      var style: UIButton.Configuration = button.isEnabled ? .prominentGlass() : .glass()
      style.cornerStyle = .capsule
      style.contentInsets = .init(top: 9, leading: 12, bottom: 9, trailing: 12)
      style.baseBackgroundColor = button.isEnabled ? .brandPrimary : nil
      let opacity: CGFloat = button.traitCollection.userInterfaceStyle == .dark ? 0.34 : 0.5
      title.textColor = button.isEnabled ? .textOnBrand : .textPrimary.withAlphaComponent(opacity)
      button.configuration = style
    }
    self.setNeedsUpdateConfiguration()
  }

  func applyCardAction(isLike: Bool) {
    var style = UIButton.Configuration.filled()
    style.title = isLike ? "좋아요" : "패스"
    style.image = UIImage(named: isLike ? "RecommendationLike" : "RecommendationPass")
    style.imagePadding = 4
    style.contentInsets = .init(top: 2, leading: 4, bottom: 0, trailing: 4)
    style.cornerStyle = .capsule
    style.baseBackgroundColor = isLike ? .brandPrimary : .backgroundElevatedSubtle
    style.baseForegroundColor = isLike ? .textOnBrand : .textOnElevated
    style.titleTextAttributesTransformer = Self.titleFont(.recommendationHeading(18))
    self.configuration = style
  }

  func applyCategoryTab(title: String, active: Bool) {
    var style = UIButton.Configuration.plain()
    style.title = title
    style.baseForegroundColor = active ? .textOnBrandMuted : .textSecondary
    style.contentInsets = .init(top: 0, leading: 4, bottom: 0, trailing: 4)
    style.titleTextAttributesTransformer = Self.titleFont(
      .recommendationText(active ? 15 : 14, weight: active ? "Bold" : "SemiBold")
    )
    self.configuration = style
    self.backgroundColor = active ? .backgroundBrandMuted : .backgroundSurface
    self.layer.cornerRadius = 14
    self.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
    self.layer.borderWidth = active ? 0 : 1
  }

  private static func titleFont(_ font: UIFont) -> UIConfigurationTextAttributesTransformer {
    UIConfigurationTextAttributesTransformer { attributes in
      var result = attributes
      result.font = font
      return result
    }
  }
}
