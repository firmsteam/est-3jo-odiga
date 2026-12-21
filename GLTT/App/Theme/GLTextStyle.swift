import UIKit

/// 기본 글자 크기 설정을 기준으로 정의한 Figma GL 텍스트 스타일.
struct GLTextStyle {
  static let display = Self(.jua, 40, 48, .largeTitle)
  static let titleLarge = Self(.jua, 28, 36, .title1)
  static let titleHome = Self(.jua, 24, 30, .title2)
  static let title1 = Self(.jua, 22, 30, .title2)
  static let title2 = Self(.jua, 19, 26, .title3)
  static let title3 = Self(.jua, 18, 22, .title3)
  static let headline = Self(.semiBold, 17, 24, .headline)
  static let body = Self(.regular, 15, 22, .body)
  static let bodyStrong = Self(.extraBold, 15, 22, .body)
  static let callout = Self(.semiBold, 14, 20, .callout)
  static let button = Self(.bold, 16, 22, .body)
  static let buttonDisplay = Self(.jua, 18, 24, .body)
  static let caption = Self(.regular, 12, 16, .caption1)
  static let captionStrong = Self(.bold, 12, 16, .caption1)
  static let numberLarge = Self(.bold, 28, 34, .title1)

  private enum Face: String {
    case jua = "Jua-Regular"
    case regular = "AppleSDGothicNeo-Regular"
    case semiBold = "AppleSDGothicNeo-SemiBold"
    case bold = "AppleSDGothicNeo-Bold"
    case extraBold = "AppleSDGothicNeo-ExtraBold"

    var fallbackWeight: UIFont.Weight {
      switch self {
      case .regular: .regular
      case .semiBold: .semibold
      case .jua, .bold: .bold
      case .extraBold: .heavy
      }
    }
  }

  private let face: Face
  private let size: CGFloat
  let lineHeight: CGFloat
  private let systemStyle: UIFont.TextStyle

  private init(
    _ face: Face,
    _ size: CGFloat,
    _ lineHeight: CGFloat,
    _ systemStyle: UIFont.TextStyle
  ) {
    self.face = face
    self.size = size
    self.lineHeight = lineHeight
    self.systemStyle = systemStyle
  }

  var font: UIFont {
    UIFont(name: self.face.rawValue, size: self.size)
      ?? .systemFont(ofSize: self.size, weight: self.face.fallbackWeight)
  }

  func scaledFont(compatibleWith traits: UITraitCollection? = nil) -> UIFont {
    let metrics = UIFontMetrics(forTextStyle: self.systemStyle)
    return metrics.scaledFont(for: self.font, compatibleWith: traits)
  }

  func apply(to label: UILabel) {
    label.font = self.scaledFont(compatibleWith: label.traitCollection)
    label.adjustsFontForContentSizeCategory = true
  }

  func attributes(for label: UILabel) -> [NSAttributedString.Key: Any] {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = label.textAlignment
    paragraph.lineBreakMode = label.lineBreakMode
    let metrics = UIFontMetrics(forTextStyle: self.systemStyle)
    let height = metrics.scaledValue(for: self.lineHeight, compatibleWith: label.traitCollection)
    paragraph.minimumLineHeight = height
    paragraph.maximumLineHeight = height
    return [
      .font: self.scaledFont(compatibleWith: label.traitCollection),
      .paragraphStyle: paragraph,
    ]
  }
}
