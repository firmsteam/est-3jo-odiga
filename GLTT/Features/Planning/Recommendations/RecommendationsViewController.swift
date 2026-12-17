import UIKit

final class RecommendationsViewController: UIViewController {

  // MARK: - IBOutlets

  @IBOutlet private weak var progressStackView: UIStackView!
  @IBOutlet private weak var stepLabel: UILabel!
  @IBOutlet private weak var instructionLabel: UILabel!
  @IBOutlet private weak var categoryScrollView: UIScrollView!
  @IBOutlet private weak var categoryStackView: UIStackView!
  @IBOutlet private weak var cardContainerView: UIView!
  @IBOutlet private weak var likeCountLabel: UILabel!
  @IBOutlet private weak var swipeGuideLabel: UILabel!
  @IBOutlet private weak var cardContentView: UIView!
  @IBOutlet private weak var nextButton: UIButton!
  @IBOutlet private weak var emptyStateView: UIView!
  @IBOutlet private weak var emptyTitleLabel: UILabel!
  @IBOutlet private weak var emptyDescriptionLabel: UILabel!
  @IBOutlet private weak var retryButton: UIButton!

  // MARK: - Planning State

  var draft = PlanningDraft() {
    didSet { self.onDraftChange?(self.draft) }
  }

  var onDraftChange: ((PlanningDraft) -> Void)?

  // MARK: - Card Deck

  private enum Layout {
    static let visibleCardCount = 3
    static let cardOffset: CGFloat = 12
    static let maximumRotation: CGFloat = .pi / 18
    static let swipeThreshold: CGFloat = 0.3
    static let returnDuration: TimeInterval = 0.28
  }

  private enum Choice {
    case pass
    case like
  }

  private enum Interaction {
    case idle
    case dragging
    case animating
  }

  private var interaction = Interaction.idle
  private lazy var deck = RecommendationDeck(places: Self.samplePlaces, draft: self.draft)
  private var categoryButtons: [PlaceCategory: UIButton] = [:]
  private var cards: [PlaceCardView] = []

  // MARK: - View Lifecycle

  override func viewDidLoad() {
    super.viewDidLoad()

    self.cardContainerView.layer.cornerRadius = 24
    self.likeCountLabel.layer.cornerRadius = 14
    self.likeCountLabel.clipsToBounds = true
    self.emptyStateView.layer.cornerRadius = PlaceCardView.cornerRadius
    self.retryButton.addTarget(
      self,
      action: #selector(self.retryButtonDidTap),
      for: .touchUpInside
    )
    if self.draft.selectedCategories.isEmpty {
      self.draft.setCategories([.restaurant])
    }
    self.configureCategories()
    self.displayCards()
  }

  // MARK: - Categories

  private func configureCategories() {
    for category in self.draft.selectedCategories {
      let button = UIButton(type: .system)
      button.addAction(
        UIAction { [weak self] _ in
          self?.categoryButtonDidTap(category)
        },
        for: .touchUpInside
      )
      self.categoryStackView.addArrangedSubview(button)
      self.categoryButtons[category] = button
    }
    self.updateCategories()
  }

  private func categoryButtonDidTap(_ category: PlaceCategory) {
    guard self.interaction == .idle, category != self.deck.category else { return }
    self.deck.select(category)
    self.updateCategories()
    self.displayCards()
  }

  private func updateCategories() {
    for (category, button) in self.categoryButtons {
      let active = category == self.deck.category
      var configuration = UIButton.Configuration.tinted()
      configuration.title = category.displayName
      configuration.cornerStyle = .capsule
      configuration.baseForegroundColor = active ? .black : .label
      configuration.background.backgroundColor =
        active ? .systemOrange : .secondarySystemBackground
      configuration.image = active ? UIImage(systemName: "checkmark") : nil
      configuration.imagePadding = 4
      button.configuration = configuration
      if active {
        button.accessibilityTraits.insert(.selected)
      } else {
        button.accessibilityTraits.remove(.selected)
      }
    }

    guard let category = self.deck.category, let button = self.categoryButtons[category] else {
      return
    }
    self.view.layoutIfNeeded()
    let rect = button.convert(button.bounds, to: self.categoryScrollView)
    self.categoryScrollView.scrollRectToVisible(
      rect,
      animated: !UIAccessibility.isReduceMotionEnabled
    )
  }

  // MARK: - Cards

  private func displayCards() {
    let places = self.deck.remainingPlaces
    self.emptyStateView.isHidden = !places.isEmpty
    self.swipeGuideLabel.isHidden = places.isEmpty
    if let state = self.deck.emptyState {
      self.configureEmptyState(state)
    }

    let visiblePlaces = places.prefix(Layout.visibleCardCount)
    while self.cards.count > visiblePlaces.count {
      self.cards.removeLast().removeFromSuperview()
    }

    for (index, place) in visiblePlaces.enumerated() {
      if index == self.cards.count {
        self.addCard()
      }

      let card = self.cards[index]
      card.configure(place: place, image: Self.sampleImage(for: place))
      card.isUserInteractionEnabled = index == 0
      card.accessibilityElementsHidden = index != 0
    }
    self.updateCardPositions(horizontalOffset: 0)
    self.updateLikeCount()
  }

  private func updateLikeCount() {
    self.nextButton.isEnabled = self.draft.likedPlacesByCategory.values.contains { !$0.isEmpty }
    guard let category = self.deck.category else { return }
    let count = self.draft.likedPlacesByCategory[category]?.count ?? 0
    let limit = PlanningDraft.maximumLikesPerCategory
    self.likeCountLabel.text = "\(count) / \(limit)"
    self.cards.first?.setLikeEnabled(count < limit)
  }

  private func addCard() {
    let card = PlaceCardView.make()
    card.onPass = { [weak self, weak card] in
      self?.buttonDidTap(.pass, on: card)
    }
    card.onLike = { [weak self, weak card] in
      self?.buttonDidTap(.like, on: card)
    }
    let pan = UIPanGestureRecognizer(target: self, action: #selector(self.cardDidPan(_:)))
    pan.maximumNumberOfTouches = 1
    pan.delegate = self
    card.addGestureRecognizer(pan)
    card.translatesAutoresizingMaskIntoConstraints = false
    // 새 카드는 기존 카드 아래, 고정 안내 카드 바로 위에 놓는다.
    self.cardContentView.insertSubview(card, aboveSubview: self.emptyStateView)
    NSLayoutConstraint.activate([
      card.topAnchor.constraint(equalTo: self.emptyStateView.topAnchor),
      card.leadingAnchor.constraint(equalTo: self.emptyStateView.leadingAnchor),
      card.trailingAnchor.constraint(equalTo: self.emptyStateView.trailingAnchor),
      card.bottomAnchor.constraint(equalTo: self.emptyStateView.bottomAnchor)
    ])
    self.cards.append(card)
  }

  // MARK: - Empty State

  private func configureEmptyState(_ state: RecommendationDeck.EmptyState) {
    self.retryButton.isHidden = state == .maximumRadius
    self.emptyDescriptionLabel.isHidden = state == .exhausted
    switch state {
    case .noPlaces:
      self.emptyTitleLabel.text = "선택한 범위 내에 추천 장소가 없어요."
      self.emptyDescriptionLabel.text = "탐색 범위를 다시 설정해주세요."
    case .exhausted:
      self.emptyTitleLabel.text = "탐색 범위를 다시 설정해주세요."
    case .maximumRadius:
      self.emptyTitleLabel.text = "이 근처에는 표시할 수 있는 장소가 없어요."
      self.emptyDescriptionLabel.text = "위치를 옮겨서 다시 시도해주세요."
    }
  }

  @objc private func retryButtonDidTap() {
    guard self.navigationController?.topViewController === self else { return }
    self.navigationController?.popViewController(animated: true)
  }

  // MARK: - Card Drag

  @objc private func cardDidPan(_ pan: UIPanGestureRecognizer) {
    guard self.interaction != .animating, pan.view === self.cards.first else { return }

    let offset = pan.translation(in: self.cardContentView).x
    switch pan.state {
    case .began, .changed:
      self.interaction = .dragging
      self.updateCardPositions(horizontalOffset: offset)
    case .ended:
      guard let card = self.cards.first,
            abs(offset) >= card.bounds.width * Layout.swipeThreshold
      else {
        self.finishInteraction(nil)
        return
      }
      self.finishInteraction(offset < 0 ? .pass : .like)
    case .cancelled, .failed:
      self.finishInteraction(nil)
    default:
      break
    }
  }

  private func buttonDidTap(_ choice: Choice, on card: PlaceCardView?) {
    guard self.interaction == .idle, card === self.cards.first else { return }
    self.finishInteraction(choice)
  }

  /// 선택이 취소되거나 좋아요 한도에 도달하면 현재 카드를 복귀시킨다.
  private func finishInteraction(_ choice: Choice?) {
    guard self.interaction != .animating,
          let place = self.deck.remainingPlaces.first,
          let card = self.cards.first
    else {
      return
    }

    self.interaction = .animating
    let accepted = choice == .pass || (choice == .like && self.draft.like(place))
    let direction: CGFloat = choice == .like ? 1 : -1
    let distance = self.view.bounds.width + card.bounds.height * 0.1
    let target = accepted ? direction * distance : 0

    UIView.animate(
      withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : Layout.returnDuration,
      delay: 0,
      options: [.beginFromCurrentState, .curveEaseOut],
      animations: {
        self.updateCardPositions(horizontalOffset: target)
      },
      completion: { _ in
        if accepted {
          self.advanceCard(afterLike: choice == .like)
        }
        self.interaction = .idle
      }
    )
  }

  private func advanceCard(afterLike: Bool) {
    let previous = self.deck.category
    self.deck.advance(afterLike: afterLike, draft: self.draft)
    if previous != self.deck.category {
      self.updateCategories()
    }
    let usedCard = self.cards.removeFirst()

    // 맨 뒤에 표시할 장소가 있을 때만 넘긴 뷰를 다시 사용한다.
    if self.deck.remainingPlaces.count > self.cards.count {
      self.cardContentView.insertSubview(usedCard, aboveSubview: self.emptyStateView)
      self.cards.append(usedCard)
    } else {
      usedCard.removeFromSuperview()
    }

    self.displayCards()
  }

  private func updateCardPositions(horizontalOffset: CGFloat) {
    guard let frontCard = self.cards.first else { return }

    let width = max(frontCard.bounds.width, 1)
    let fraction = min(max(horizontalOffset / width, -1), 1)
    let angle = UIAccessibility.isReduceMotionEnabled ? 0 : fraction * Layout.maximumRotation
    frontCard.transform = CGAffineTransform(translationX: horizontalOffset, y: 0)
      .rotated(by: angle)

    // 좌우 어느 방향으로 밀어도 뒤쪽 카드는 한 단계까지만 올라온다.
    let progress = min(abs(fraction) * 2, 1)
    for (index, card) in self.cards.enumerated().dropFirst() {
      let offset = (CGFloat(index) - progress) * Layout.cardOffset
      card.transform = CGAffineTransform(translationX: 0, y: offset)
    }
  }

  // MARK: - Sample Data

  private static let samples: [(id: String, name: String, hours: String, symbol: String)] = [
    (
      "sample-1",
      "본연 흑돼지 본점",
      "11:00~21:00 (라스트오더 20:30) / 매주 화요일 휴무",
      "fork.knife"
    ),
    ("sample-2", "제주 고기국수", "09:00~20:00", "takeoutbag.and.cup.and.straw.fill"),
    ("sample-3", "제주 갈치조림", "10:00~21:00", "fish.fill"),
    ("sample-4", "제주 해물라면", "10:00~19:00", "flame.fill"),
    ("sample-5", "제주 전복뚝배기", "08:00~20:00", "frying.pan.fill")
  ]

  private static let categorySamples: [PlaceCategory: (symbol: String, names: [String])] = [
    .cafe: (
      "cup.and.saucer.fill",
      ["귤밭 카페", "바다 커피", "오름 찻집", "돌담 디저트"]
    ),
    .nature: (
      "leaf.fill",
      ["비자림", "용눈이오름", "협재해변", "사려니숲길"]
    ),
    .activity: (
      "figure.surfing",
      ["중문 서핑", "월정리 카약", "해안 자전거", "제주 승마"]
    ),
    .culture: (
      "building.columns.fill",
      ["제주목 관아", "제주민속촌", "해녀박물관", "제주돌문화공원"]
    )
  ]

  private static let samplePlaces = samples.map { id, name, hours, _ in
    Place(
      id: id,
      name: name,
      category: .restaurant,
      coordinate: Coordinate(latitude: 33.5, longitude: 126.5),
      openingHours: hours
    )
  } + categorySamples.flatMap { category, sample in
    sample.names.enumerated().map { index, name in
      Place(
        id: "sample-\(category.rawValue)-\(index)",
        name: name,
        category: category,
        coordinate: Coordinate(latitude: 33.5, longitude: 126.5)
      )
    }
  }

  private static func sampleImage(for place: Place) -> UIImage? {
    let symbol = Self.categorySamples[place.category]?.symbol
      ?? Self.samples.first(where: { $0.id == place.id })?.symbol
    guard let symbol else { return nil }
    return UIImage(
      systemName: symbol,
      withConfiguration: UIImage.SymbolConfiguration(pointSize: 48)
    )
  }
}

extension RecommendationsViewController: UIGestureRecognizerDelegate {
  func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
    guard self.interaction == .idle,
          let pan = gestureRecognizer as? UIPanGestureRecognizer,
          pan.view === self.cards.first
    else {
      return false
    }

    let velocity = pan.velocity(in: self.cardContentView)
    return abs(velocity.x) > abs(velocity.y)
  }
}
