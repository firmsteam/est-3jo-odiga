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
  @IBOutlet private weak var completionIcon: UIImageView!
  @IBOutlet private weak var emptyStack: UIStackView!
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
    static let cardOffset: CGFloat = 13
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
  private lazy var deck = RecommendationDeck(draft: self.draft)
  private let details = RecommendationDetails()
  private let service = TourismPlaceService()
  private let loadingIndicator = UIActivityIndicatorView(style: .medium)
  private var request: Task<Void, Never>? {
    didSet {
      if self.request == nil {
        self.loadingIndicator.stopAnimating()
      } else {
        self.loadingIndicator.startAnimating()
      }
    }
  }

  private var isShowingSelection = false
  private enum BottomAction {
    case filters
    case resume
    case refresh
    case reselect
  }

  private var bottomAction = BottomAction.filters
  private var locationRequest: PlanningLocationService?
  private var searchOrigins: [PlaceCategory: Coordinate] = [:]
  private var categoryButtons: [PlaceCategory: UIButton] = [:]
  private var cards: [PlaceCardView] = []

  // MARK: - View Lifecycle

  override func viewDidLoad() {
    super.viewDidLoad()

    self.view.tintColor = .textBrand
    self.configureAppearance()
    self.cardContainerView.layer.cornerRadius = 24
    self.likeCountLabel.layer.cornerRadius = 14
    self.likeCountLabel.clipsToBounds = true
    self.loadingIndicator.hidesWhenStopped = true
    self.loadingIndicator.color = .textOnBrandMuted
    self.loadingIndicator.accessibilityLabel = "추천 정보 불러오는 중"
    self.loadingIndicator.translatesAutoresizingMaskIntoConstraints = false
    self.cardContainerView.addSubview(self.loadingIndicator)
    NSLayoutConstraint.activate([
      self.loadingIndicator.leadingAnchor.constraint(
        equalTo: self.likeCountLabel.trailingAnchor,
        constant: 8
      ),
      self.loadingIndicator.centerYAnchor.constraint(equalTo: self.likeCountLabel.centerYAnchor)
    ])
    self.emptyStateView.layer.cornerRadius = PlaceCardView.cornerRadius
    self.retryButton.addTarget(
      self,
      action: #selector(self.retryButtonDidTap),
      for: .touchUpInside
    )
    self.nextButton.addTarget(
      self,
      action: #selector(self.nextButtonDidTap),
      for: .touchUpInside
    )
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(self.refreshHours),
      name: UIApplication.didBecomeActiveNotification,
      object: nil
    )
    self.configureCategories()
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    let border = UIColor.borderSubtle.resolvedColor(with: self.traitCollection).cgColor
    for button in self.categoryButtons.values {
      button.layer.borderColor = border
    }
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    self.navigationController?.setNavigationBarHidden(false, animated: animated)
    self.deck.restoreOpenPlaces(hoursByID: self.details.hoursByID)
    self.showCurrentCategory()
  }

  override func viewDidDisappear(_ animated: Bool) {
    super.viewDidDisappear(animated)
    self.isShowingSelection = false
    self.cancelLocationRequest()
    self.request?.cancel()
    self.request = nil
  }

  private func configureAppearance() {
    let appearance = UINavigationBarAppearance()
    appearance.configureWithTransparentBackground()
    appearance.titleTextAttributes = [
      .font: UIFont.recommendationText(17),
      .foregroundColor: UIColor.textPrimary
    ]
    self.navigationItem.standardAppearance = appearance
    self.navigationItem.scrollEdgeAppearance = appearance
    for segment in self.progressStackView.arrangedSubviews {
      segment.layer.cornerRadius = 2
    }
    self.stepLabel.font = .recommendationText(12, weight: "Bold")
    self.stepLabel.textColor = .textTertiary
    self.instructionLabel.font = .recommendationHeading(19)
    let paragraph = NSMutableParagraphStyle()
    paragraph.minimumLineHeight = 26
    self.instructionLabel.attributedText = NSAttributedString(
      string: self.instructionLabel.text ?? "",
      attributes: [.paragraphStyle: paragraph, .baselineOffset: 3]
    )
    self.likeCountLabel.font = .recommendationText(12, weight: "Bold")
    self.likeCountLabel.backgroundColor = .backgroundElevated
    self.likeCountLabel.textColor = .textOnElevated
    self.swipeGuideLabel.font = .recommendationText(12, weight: "Bold")
    self.swipeGuideLabel.textColor = .textOnBrandMutedSecondary
    self.emptyStateView.backgroundColor = .backgroundElevated
    self.emptyTitleLabel.font = .recommendationHeading(18)
    self.emptyTitleLabel.textColor = .textOnElevated
    self.emptyDescriptionLabel.font = .recommendationText(14)
    self.emptyDescriptionLabel.textColor = .textOnElevatedSecondary
    self.emptyStack.isLayoutMarginsRelativeArrangement = true
    self.emptyStack.directionalLayoutMargins.top = 12
    self.emptyStack.spacing = 2
    self.emptyTitleLabel.heightAnchor.constraint(
      greaterThanOrEqualToConstant: 22
    ).isActive = true
    self.emptyStack.setCustomSpacing(20, after: self.completionIcon)
    self.emptyStack.setCustomSpacing(16, after: self.emptyDescriptionLabel)
    self.completionIcon.image = UIImage(named: "RecommendationComplete")
    self.completionIcon.tintColor = .textOnBrand
    self.completionIcon.backgroundColor = .brandPrimary
    self.completionIcon.layer.cornerRadius = 52
    self.cardContainerView.layer.maskedCorners = [
      .layerMaxXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMaxYCorner
    ]
    self.nextButton.applyRecommendationNextStyle()
    var retry = UIButton.Configuration.filled()
    retry.cornerStyle = .capsule
    retry.baseBackgroundColor = .brandPrimary
    retry.baseForegroundColor = .textOnBrand
    retry.contentInsets = .init(top: 11, leading: 12, bottom: 11, trailing: 12)
    retry.titleTextAttributesTransformer = .init { attributes in
      var title = attributes
      title.font = .recommendationText(16, weight: "Bold")
      return title
    }
    self.retryButton.configuration = retry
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
      let width: CGFloat = category == .restaurant || category == .cafe ? 62 : 92
      button.widthAnchor.constraint(equalToConstant: width).isActive = true
      self.categoryStackView.addArrangedSubview(button)
      self.categoryButtons[category] = button
    }
    self.updateCategories()
  }

  private func categoryButtonDidTap(_ category: PlaceCategory) {
    guard self.interaction == .idle, category != self.deck.category else { return }
    self.deck.select(category)
    self.deck.restoreOpenPlaces(hoursByID: self.details.hoursByID)
    self.updateCategories()
    self.showCurrentCategory()
  }

  private func updateCategories() {
    for (category, button) in self.categoryButtons {
      let active = category == self.deck.category
      let title: String
      switch category {
      case .restaurant: title = "식당"
      case .nature: title = "자연/힐링"
      default: title = category.displayName
      }
      button.applyCategoryTab(title: title, active: active)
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

  // MARK: - Nearby Places

  @objc private func refreshHours() {
    guard self.viewIfLoaded?.window != nil, self.interaction == .idle,
          !self.isShowingSelection, self.request == nil,
          self.deck.restoreOpenPlaces(hoursByID: self.details.hoursByID)
            || !self.deck.readyPlaces.isEmpty
    else {
      return
    }
    self.showCurrentCategory()
  }

  private enum Search {
    static let maxChecks = 12
  }

  private func showCurrentCategory(checksLeft: Int = Search.maxChecks) {
    self.request?.cancel()
    self.request = nil
    self.cancelLocationRequest()
    self.bottomAction = .filters
    if self.deck.emptyState(draft: self.draft) == .completed {
      self.displayCards(state: .completed)
      return
    }
    let now = Date()
    self.deck.prioritizeRemaining(hoursByID: self.details.hoursByID, at: now)
    self.deck.removeClosedPlaces(hoursByID: self.details.hoursByID, at: now)
    self.displayCards(state: self.deck.emptyState(draft: self.draft))
    guard let category = self.deck.category,
          let origin = self.draft.origin,
          let radius = self.draft.radiusMeters
    else {
      self.configureEmptyState(.noPlaces)
      self.emptyTitleLabel.text = "탐색 조건을 확인해주세요."
      return
    }

    let pending = self.deck.uncheckedPlaces(limit: Layout.visibleCardCount)
    if !pending.isEmpty {
      guard checksLeft > 0 else {
        if self.deck.readyPlaces.isEmpty {
          self.bottomAction = .resume
          self.emptyTitleLabel.text = "지금 방문할 수 있는 장소를 더 찾아볼까요?"
          self.emptyDescriptionLabel.isHidden = true
          self.retryButton.configuration?.title = "계속 찾기"
          self.retryButton.isHidden = false
        }
        return
      }
      self.prepareCards(Array(pending.prefix(checksLeft)), for: category, checksLeft: checksLeft)
      return
    }

    guard let page = self.deck.nextPage else { return }
    self.emptyTitleLabel.text = "주변 장소를 찾고 있어요."
    self.emptyDescriptionLabel.isHidden = true
    self.retryButton.isHidden = true
    // 다른 카테고리에서 위치를 갱신해도 이어 받는 페이지의 검색 중심은 유지한다.
    let center = page == 1 ? origin : self.searchOrigins[category] ?? origin
    self.searchOrigins[category] = center
    let query = RecommendationQuery(category: category, origin: center, radiusMeters: radius)
    self.request = Task { [weak self, service, details] in
      do {
        async let nearby = query.fetch(using: service, page: page)
        var classifications: [String: String] = [:]
        if category == .restaurant || category == .cafe {
          classifications = (try? await details.foodClassifications()) ?? [:]
        }
        let result = try await nearby
        try Task.checkCancellation()
        guard let self, self.deck.category == category else { return }
        let hasMore = result.page == page && !result.places.isEmpty && result.pageSize > 0
          && result.page * result.pageSize < result.totalCount
        self.deck.receive(
          result.places.compactMap { query.place(from: $0, classifications: classifications) },
          for: category,
          nextPage: hasMore ? page + 1 : nil,
          draft: self.draft
        )
        self.request = nil
        self.showCurrentCategory(checksLeft: checksLeft)
      } catch {
        guard !Task.isCancelled, let self, self.deck.category == category else { return }
        self.request = nil
        self.bottomAction = .resume
        self.emptyTitleLabel.text = "장소를 불러오지 못했어요."
        self.emptyDescriptionLabel.isHidden = true
        self.retryButton.configuration?.title = "다시 시도"
        self.retryButton.isHidden = false
      }
    }
  }

  /// 화면에 걸친 카드만 병렬 조회한다. 상세 조회 실패는 영업 여부 미상으로 처리한다.
  private func prepareCards(_ places: [Place], for category: PlaceCategory, checksLeft: Int) {
    if self.deck.readyPlaces.isEmpty {
      self.emptyTitleLabel.text = "장소 정보를 확인하고 있어요."
      self.emptyDescriptionLabel.isHidden = true
      self.retryButton.isHidden = true
    }
    self.request = Task { [weak self, details] in
      var images: [String: UIImage] = [:]
      await withTaskGroup(of: (String, UIImage?).self) { group in
        for place in places {
          group.addTask {
            guard let image = await details.thumbnail(for: place), !Task.isCancelled else {
              return (place.id, nil)
            }
            if place.openingHours == nil {
              _ = try? await details.openingHours(for: place)
            }
            return (place.id, image)
          }
        }
        for await (id, image) in group {
          images[id] = image
        }
      }
      guard !Task.isCancelled, let self, self.deck.category == category else { return }
      self.request = nil
      self.deck.markChecked(places, images: images, hoursByID: details.hoursByID)
      if self.interaction == .idle {
        self.showCurrentCategory(checksLeft: checksLeft - images.count)
      }
    }
  }

  // MARK: - Cards

  private func displayCards(state: RecommendationDeck.EmptyState?) {
    let places: ArraySlice<Place> = state == nil ? self.deck.readyPlaces : []
    self.emptyStateView.isHidden = !places.isEmpty
    // 시안의 캐릭터 자리는 비워 두고 완료 상태에서만 체크를 표시한다.
    self.completionIcon.isHidden = state == nil || state == .outsideHours
    self.completionIcon.alpha = state == .completed ? 1 : 0
    if let state {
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
      guard let image = self.deck.images[place.id] else { continue }
      card.configure(
        place: place,
        image: image,
        hours: place.openingHours ?? self.details.hoursByID[place.id]
      )
      card.isUserInteractionEnabled = index == 0
      card.accessibilityElementsHidden = index != 0
    }
    self.updateCardPositions(horizontalOffset: 0)
    self.updateLikeCount()
  }

  private func updateLikeCount() {
    self.nextButton.isEnabled = self.draft.hasLikesInEveryCategory && !self.isShowingSelection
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
    let maximum = self.draft.radiusMeters == PlanningDraft.availableRadiiMeters.max()
    self.bottomAction = .filters
    self.retryButton.configuration?.title = "거리 다시 선택"
    self.retryButton.isHidden = false
    self.emptyDescriptionLabel.isHidden = false

    switch state {
    case .noPlaces:
      self.emptyTitleLabel.text = "선택한 거리 내에 추천 장소가 없어요"
      self.emptyDescriptionLabel.text = "거리를 다시 선택해 주세요."
    case .exhausted:
      self.emptyTitleLabel.text = "카드를 모두 넘겼어요"
      self.emptyDescriptionLabel.text = maximum
        ? "다른 카테고리의 장소를 만나보세요."
        : "거리를 넓혀서 새로운 장소를 만나보세요."
      if maximum { self.retryButton.configuration?.title = "카테고리 다시 선택" }
    case .maximumRadius:
      self.emptyTitleLabel.text = "이 근처에는 표시할 수 있는 장소가 없어요"
      self.emptyDescriptionLabel.text = "위치를 옮겨서 다시 시도해주세요."
      self.retryButton.configuration?.title = "새로 고침"
      self.bottomAction = .refresh
    case .completed:
      self.emptyTitleLabel.text = "이 카테고리의 3가지 선택을 모두 마쳤어요!"
      self.emptyDescriptionLabel.text = "다음 카테고리의 장소를 선택해보세요."
      self.retryButton.configuration?.title = "재선택"
      self.bottomAction = .reselect
    case .outsideHours:
      self.emptyTitleLabel.text = "지금은 추천할 수 있는 장소가 없어요."
      self.emptyDescriptionLabel.text = maximum
        ? "다른 카테고리를 선택하거나 다른 시간에 다시 시도해주세요."
        : "탐색 범위를 넓히거나 다른 시간에 다시 시도해주세요."
      self.retryButton.configuration?.title = maximum ? "카테고리 다시 선택" : "탐색 범위 다시 설정"
    }
  }

  @objc private func retryButtonDidTap() {
    guard self.navigationController?.topViewController === self,
          self.locationRequest == nil, self.request == nil, !self.retryButton.isHidden
    else {
      return
    }
    switch self.bottomAction {
    case .filters:
      self.navigationController?.popViewController(animated: true)
    case .resume:
      self.showCurrentCategory()
    case .reselect:
      guard let category = self.deck.category else { return }
      self.draft.clearSelections(in: category)
      self.deck.restartCurrentCategory()
      self.showCurrentCategory()
    case .refresh:
      self.refreshLocation()
    }
  }

  private func cancelLocationRequest() {
    self.locationRequest?.deactivate()
    self.locationRequest = nil
  }

  private func refreshLocation() {
    let service = PlanningLocationService()
    self.locationRequest = service
    self.retryButton.isHidden = true
    self.emptyDescriptionLabel.isHidden = true
    self.emptyTitleLabel.text = "현재 위치를 확인하고 있어요."
    service.onStateChange = { [weak self, weak service] state in
      guard let self, let service, self.locationRequest === service else { return }
      switch state {
      case .awaitingAuthorization, .locating:
        return
      case .available(let coordinate):
        self.cancelLocationRequest()
        self.draft.origin = coordinate
        self.deck.restartCurrentCategory()
        self.showCurrentCategory()
      case .denied, .failed:
        self.cancelLocationRequest()
        self.emptyTitleLabel.text = "현재 위치를 확인하지 못했어요."
        self.emptyDescriptionLabel.text = "위치 권한을 확인하고 다시 시도해주세요."
        self.emptyDescriptionLabel.isHidden = false
        self.retryButton.configuration?.title = "다시 시도"
        self.retryButton.isHidden = false
      }
    }
    service.activate()
  }

  // MARK: - Place Selection

  @objc private func nextButtonDidTap() {
    guard self.draft.hasLikesInEveryCategory,
          self.interaction == .idle,
          !self.isShowingSelection,
          self.navigationController?.topViewController === self,
          self.navigationController?.transitionCoordinator == nil
    else {
      return
    }

    self.nextButton.isEnabled = false
    self.isShowingSelection = true
    self.request?.cancel()
    self.request = nil
    self.cancelLocationRequest()
    self.showPlaceSelection()
  }

  private func showPlaceSelection() {
    guard let navigation = self.navigationController,
          navigation.topViewController === self,
          !self.isMovingFromParent
    else {
      return
    }

    let storyboard = UIStoryboard(name: "PlaceSelection", bundle: nil)
    guard let selection = storyboard.instantiateInitialViewController()
      as? PlaceSelectionViewController
    else {
      assertionFailure("장소 확정 화면의 초기 컨트롤러를 확인해주세요.")
      return
    }

    selection.configure(with: self.draft.selectionDraft(hoursByID: self.details.hoursByID))
    selection.onBack = { [weak self, weak selection] draft in
      guard let self, let selection,
            let navigation = self.navigationController,
            navigation.topViewController === selection,
            navigation.transitionCoordinator == nil
      else {
        return
      }
      self.draft = draft
      navigation.popViewController(animated: true)
    }
    selection.hidesBottomBarWhenPushed = true
    navigation.setNavigationBarHidden(true, animated: true)
    navigation.pushViewController(selection, animated: true)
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

    if RecommendationHours.isClosed(place.openingHours ?? self.details.hoursByID[place.id]) {
      self.interaction = .idle
      self.showCurrentCategory()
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
        self.interaction = .idle
        if accepted {
          self.advanceCard(afterLike: choice == .like)
        } else if self.request == nil {
          self.showCurrentCategory()
        }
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

    // 같은 카테고리에서 다음 카드의 정보를 조회 중이면 기존 요청을 이어 쓴다.
    if previous == self.deck.category, self.request != nil,
       self.deck.emptyState(draft: self.draft) != .completed {
      self.displayCards(state: nil)
      if self.deck.readyPlaces.isEmpty {
        self.emptyTitleLabel.text = "장소 정보를 확인하고 있어요."
        self.emptyDescriptionLabel.isHidden = true
        self.retryButton.isHidden = true
      }
      return
    }
    self.showCurrentCategory()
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
