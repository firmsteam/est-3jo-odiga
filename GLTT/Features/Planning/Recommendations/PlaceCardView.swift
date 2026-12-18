import UIKit

final class PlaceCardView: UIView {

  static let cornerRadius: CGFloat = 24

  // MARK: - IBOutlets

  @IBOutlet private weak var businessHoursLabel: UILabel!
  @IBOutlet private weak var businessHoursTitleLabel: UILabel!
  @IBOutlet private weak var buttonStackView: UIStackView!
  @IBOutlet private weak var likeButton: UIButton!
  @IBOutlet private weak var passButton: UIButton!
  @IBOutlet private weak var placeImageView: UIImageView!
  @IBOutlet private weak var placeNameLabel: UILabel!

  // MARK: - Events

  var onPass: (() -> Void)?
  var onLike: (() -> Void)?

  // MARK: - Setup

  static func make() -> PlaceCardView {
    let nib = UINib(nibName: "PlaceCardView", bundle: Bundle(for: PlaceCardView.self))
    guard let card = nib.instantiate(withOwner: nil).first as? PlaceCardView else {
      preconditionFailure("PlaceCardView.xib의 최상위 뷰 클래스를 확인해 주세요.")
    }
    return card
  }

  override func awakeFromNib() {
    super.awakeFromNib()

    self.placeImageView.tintColor = .iconSecondary
    self.backgroundColor = .backgroundElevated
    self.placeNameLabel.font = .recommendationHeading(22)
    self.placeNameLabel.textColor = .textOnElevated
    self.businessHoursTitleLabel.font = .recommendationText(12, weight: "Regular")
    self.businessHoursTitleLabel.textColor = .textOnElevatedTertiary
    self.businessHoursLabel.font = .recommendationText(14)
    self.businessHoursLabel.textColor = .textOnElevatedSecondary
    self.passButton.applyCardAction(isLike: false)
    self.likeButton.applyCardAction(isLike: true)
    self.layer.cornerRadius = Self.cornerRadius
    self.layer.shadowColor = UIColor(red: 0.122, green: 0.102, blue: 0.102, alpha: 1).cgColor
    self.layer.shadowOpacity = 0.16
    self.layer.shadowRadius = 5
    self.layer.shadowOffset = CGSize(width: 0, height: 4)
    self.placeImageView.layer.cornerRadius = 20
    self.placeImageView.setContentHuggingPriority(.defaultLow, for: .vertical)
    self.placeImageView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)

    self.passButton.addTarget(self, action: #selector(passButtonDidTap), for: .touchUpInside)
    self.likeButton.addTarget(self, action: #selector(likeButtonDidTap), for: .touchUpInside)
  }

  func configure(place: Place, image: UIImage, hours: String?) {
    self.placeImageView.contentMode = .scaleAspectFill
    self.placeImageView.image = image
    self.placeNameLabel.attributedText = NSAttributedString(
      string: place.name,
      attributes: [.baselineOffset: -2]
    )
    let paragraph = NSMutableParagraphStyle()
    paragraph.minimumLineHeight = 20
    paragraph.maximumLineHeight = 20
    paragraph.lineBreakMode = .byTruncatingTail
    self.businessHoursLabel.attributedText = NSAttributedString(
      string: hours ?? "",
      attributes: [.paragraphStyle: paragraph, .baselineOffset: 1.5]
    )
    self.businessHoursLabel.isHidden = hours?.isEmpty != false
    self.businessHoursTitleLabel.isHidden = self.businessHoursLabel.isHidden
  }

  func setLikeEnabled(_ isEnabled: Bool) {
    self.likeButton.isEnabled = isEnabled
  }

  // MARK: - Actions

  @objc private func passButtonDidTap() {
    self.onPass?()
  }

  @objc private func likeButtonDidTap() {
    self.onLike?()
  }
}
