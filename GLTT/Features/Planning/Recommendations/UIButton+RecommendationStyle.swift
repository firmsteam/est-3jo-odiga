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
    self.accessibilityLabel = title.text
    self.centerRecommendationContent(title)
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

  func applyRecommendationRetryStyle(title: UILabel) {
    var style = UIButton.Configuration.prominentGlass()
    style.cornerStyle = .capsule
    style.baseBackgroundColor = .brandPrimary
    style.contentInsets = .zero
    self.configuration = style

    title.font = .recommendationText(16, weight: "Bold")
    title.textColor = .textOnBrand
    self.centerRecommendationContent(title)
    // 로딩 중에는 스택 뷰가 숨긴 버튼의 높이를 0으로 줄일 수 있게 한다.
    let height = self.heightAnchor.constraint(equalTo: title.heightAnchor, constant: 22)
    height.priority = .init(999)
    NSLayoutConstraint.activate([
      self.widthAnchor.constraint(equalTo: title.widthAnchor, constant: 24),
      height
    ])
  }

  func applyCardAction(isLike: Bool) {
    var style: UIButton.Configuration = isLike ? .prominentGlass() : .glass()
    style.cornerStyle = .capsule
    style.baseBackgroundColor = isLike ? .brandPrimary : .backgroundElevatedSubtle
    self.configuration = style

    let title = UILabel()
    title.text = isLike ? "좋아요" : "패스"
    title.font = .recommendationHeading(18)
    title.textColor = isLike ? .textOnBrand : .textOnElevated
    self.accessibilityLabel = title.text

    let image = UIImage(named: isLike ? "RecommendationLike" : "RecommendationPass")
    let icon = UIImageView(image: image?.withRenderingMode(.alwaysTemplate))
    icon.tintColor = title.textColor
    let content = UIStackView(arrangedSubviews: [icon, title])
    content.alignment = .center
    content.spacing = 4
    self.centerRecommendationContent(content, offset: 1)
    self.configurationUpdateHandler = { button in
      content.alpha = button.isEnabled ? 1 : 0.4
    }
  }

  // 밝은 카드 위에서도 글라스의 자동 색상 보정과 관계없이 테마 색상을 유지한다.
  private func centerRecommendationContent(_ content: UIView, offset: CGFloat = 0) {
    content.isUserInteractionEnabled = false
    content.translatesAutoresizingMaskIntoConstraints = false
    self.addSubview(content)
    NSLayoutConstraint.activate([
      content.centerXAnchor.constraint(equalTo: self.centerXAnchor),
      content.centerYAnchor.constraint(equalTo: self.centerYAnchor, constant: offset)
    ])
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
