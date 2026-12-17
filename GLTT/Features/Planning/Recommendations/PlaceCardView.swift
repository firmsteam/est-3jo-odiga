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

  private var imageRequest: Task<Void, Never>?
  private var imageURL: URL?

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
    self.passButton.configuration?.baseBackgroundColor = .backgroundSubtle
    self.likeButton.applyRecommendationStyle()
    self.layer.cornerRadius = Self.cornerRadius
    self.layer.shadowColor = UIColor.black.cgColor
    self.layer.shadowOpacity = 0.14
    self.layer.shadowRadius = 5
    self.layer.shadowOffset = CGSize(width: 0, height: 4)
    self.placeImageView.layer.cornerRadius = 16
    self.placeImageView.setContentHuggingPriority(.defaultLow, for: .vertical)
    self.placeImageView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)

    self.passButton.addTarget(self, action: #selector(passButtonDidTap), for: .touchUpInside)
    self.likeButton.addTarget(self, action: #selector(likeButtonDidTap), for: .touchUpInside)
  }

  func configure(place: Place) {
    self.loadImage(place.thumbnailURL)
    self.placeNameLabel.text = place.name
    self.showOpeningHours(place.openingHours)
  }

  func showOpeningHours(_ hours: String?) {
    self.businessHoursLabel.text = hours
    self.businessHoursLabel.isHidden = hours?.isEmpty != false
    self.businessHoursTitleLabel.isHidden = self.businessHoursLabel.isHidden
  }

  private func loadImage(_ url: URL?) {
    if let url, self.imageURL == url { return }
    self.imageRequest?.cancel()
    self.imageURL = url
    self.placeImageView.contentMode = .center
    self.placeImageView.image = UIImage(systemName: "photo")
    guard let url, var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
    else {
      return
    }
    components.scheme = "https"
    guard let secureURL = components.url else { return }
    self.imageRequest = Task { [weak self] in
      do {
        let data = try await HTTPClient().data(for: URLRequest(url: secureURL))
        guard !Task.isCancelled, let self, self.imageURL == url,
              let image = UIImage(data: data)
        else {
          return
        }
        self.placeImageView.contentMode = .scaleAspectFill
        self.placeImageView.image = image
      } catch {
        if !Task.isCancelled { self?.imageURL = nil }
      }
    }
  }

  override func didMoveToSuperview() {
    super.didMoveToSuperview()
    if self.superview == nil {
      self.imageRequest?.cancel()
      self.imageURL = nil
    }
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
