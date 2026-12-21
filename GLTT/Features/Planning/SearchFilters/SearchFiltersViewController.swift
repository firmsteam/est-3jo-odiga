import CoreLocation
import UIKit

final class SearchFiltersViewController: UIViewController {
  private let radiusSlider = SearchRadiusSlider()
  private let radiusSelectionLabel = UILabel()
  private let categorySelectionLabel = UILabel()
  private let locationStatusLabel = UILabel()
  private let retryLocationButton = UIButton(type: .system)
  private let nextButton = UIButton(type: .system)
  private var categoryButtons: [SearchCategoryTile] = []

  var draft = PlanningDraft()

  private var savedPlan: RoutePlan?
  private var isCheckingReplayPermission = false
  private let locationService = PlanningLocationService()
  private weak var permissionAlert: SearchLocationPermissionAlert?
  private var isOpeningSettings = false
  private var isShowingNextScreen = false
  private var backGestureStates: [(recognizer: UIGestureRecognizer, wasEnabled: Bool)] = []

  func configure(savedPlan: RoutePlan) {
    self.savedPlan = savedPlan
    if let filters = savedPlan.searchFilters {
      self.draft.setRadius(filters.radiusMeters)
      self.draft.setCategories(filters.categories)
    } else {
      self.draft.setCategories(savedPlan.stops.map(\.category))
    }
  }

  override func viewDidLoad() {
    super.viewDidLoad()

    if self.savedPlan == nil, self.draft.radiusMeters == nil {
      self.draft.setRadius(5_000)
    }
    self.configureNavigation()
    self.configureLayout()

    self.locationService.onStateChange = { [weak self] state in
      self?.updateLocation(state)
    }

    NotificationCenter.default.addObserver(
      self,
      selector: #selector(self.sceneDidActivate(_:)),
      name: UIScene.didActivateNotification,
      object: nil
    )
    self.updateSelection()
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    self.navigationController?.setNavigationBarHidden(false, animated: animated)
    if self.transitionCoordinator?.isInteractive != true {
      self.disableBackGestures()
    }
    self.isShowingNextScreen = false
    self.updateSelection()
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    // 다음 화면에서 스와이프로 돌아왔다면 전환이 끝난 뒤 제스처를 끈다.
    self.disableBackGestures()
    if self.savedPlan == nil {
      self.locationService.activate()
    }
  }

  override func viewDidDisappear(_ animated: Bool) {
    super.viewDidDisappear(animated)
    for (recognizer, wasEnabled) in self.backGestureStates {
      recognizer.isEnabled = wasEnabled
    }
    self.backGestureStates.removeAll()
    self.locationService.deactivate()
    self.isCheckingReplayPermission = false
  }

  private func disableBackGestures() {
    guard self.backGestureStates.isEmpty,
          let navigationController = self.navigationController
    else {
      return
    }

    let recognizers = [
      navigationController.interactivePopGestureRecognizer,
      navigationController.interactiveContentPopGestureRecognizer,
    ].compactMap { $0 }
    self.backGestureStates = recognizers.map { ($0, $0.isEnabled) }
    recognizers.forEach { $0.isEnabled = false }
  }

  // MARK: - Layout

  private func configureNavigation() {
    let appearance = UINavigationBarAppearance()
    appearance.configureWithTransparentBackground()
    appearance.titleTextAttributes = [
      .font: searchFont("SemiBold", size: 17, style: .headline),
      .foregroundColor: UIColor(named: "textPrimary") ?? .label,
    ]
    self.navigationItem.standardAppearance = appearance
    self.navigationItem.scrollEdgeAppearance = appearance
  }

  private func configureLayout() {
    self.view.backgroundColor = UIColor(named: "backgroundCanvas")
    let progress = self.makeProgress()

    let scrollView = UIScrollView()
    scrollView.contentInsetAdjustmentBehavior = .never
    scrollView.showsVerticalScrollIndicator = false
    let body = self.makeBody()
    scrollView.addSubview(body)

    let fade = UIImageView(image: UIImage(named: "SearchFiltersScrollFade")?
      .withRenderingMode(.alwaysTemplate))
    fade.tintColor = UIColor(named: "backgroundCanvas")
    fade.isUserInteractionEnabled = false

    self.configureFooter()
    let footer = UIStackView(arrangedSubviews: [
      self.locationStatusLabel, self.retryLocationButton, self.nextButton,
    ])
    footer.axis = .vertical
    footer.spacing = 8

    for subview in [progress, scrollView, fade, footer] {
      subview.translatesAutoresizingMaskIntoConstraints = false
      self.view.addSubview(subview)
    }
    body.translatesAutoresizingMaskIntoConstraints = false

    let safe = self.view.safeAreaLayoutGuide
    let content = scrollView.contentLayoutGuide
    NSLayoutConstraint.activate([
      progress.topAnchor.constraint(equalTo: safe.topAnchor, constant: 4),
      progress.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 24),
      progress.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -24),
      progress.heightAnchor.constraint(equalToConstant: 4),
      scrollView.topAnchor.constraint(equalTo: progress.bottomAnchor, constant: 16),
      scrollView.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
      scrollView.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
      scrollView.bottomAnchor.constraint(equalTo: footer.topAnchor, constant: -12),
      body.topAnchor.constraint(equalTo: content.topAnchor),
      body.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
      body.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
      body.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -12),
      body.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -40),
      fade.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
      fade.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
      fade.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
      fade.heightAnchor.constraint(equalToConstant: 28),
      footer.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 20),
      footer.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -20),
      footer.bottomAnchor.constraint(equalTo: safe.bottomAnchor),
      self.nextButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 56),
    ])
  }

  private func makeProgress() -> UIStackView {
    let progress = UIStackView()
    if self.savedPlan != nil {
      progress.isHidden = true
      return progress
    }
    progress.distribution = .fillEqually
    progress.spacing = 6
    for index in 0..<4 {
      let segment = UIView()
      segment.layer.cornerRadius = 2
      segment.backgroundColor = UIColor(
        named: index == 0 ? "brandPrimary" : "backgroundDisabled"
      )
      progress.addArrangedSubview(segment)
    }
    return progress
  }

  private func makeBody() -> UIStackView {
    let step = UILabel()
    let isReplay = self.savedPlan != nil
    step.isHidden = isReplay
    step.text = "STEP 1 / 4"
    step.font = searchFont("Bold", size: 12, style: .caption1)
    step.textColor = UIColor(named: "textTertiary")
    step.adjustsFontForContentSizeCategory = true
    step.accessibilityLabel = "전체 4단계 중 1단계"

    let radiusHeader = self.makeSectionHeader(
      title: "얼마나 멀리 가볼까요?",
      hint: isReplay
        ? "저장한 일정의 탐색 범위예요."
        : "현재 위치에서 탐색할 범위를 하나 선택해 주세요.",
      badgeLabel: self.radiusSelectionLabel
    )
    self.radiusSlider.addTarget(
      self,
      action: #selector(self.radiusSliderDidChange),
      for: .valueChanged
    )
    self.radiusSlider.isUserInteractionEnabled = !isReplay
    self.radiusSlider.isHidden = isReplay && self.draft.radiusMeters == nil
    if isReplay { self.radiusSlider.accessibilityTraits = .staticText }

    let divider = UIView()
    divider.backgroundColor = UIColor(named: "borderSubtle")
    divider.heightAnchor.constraint(equalToConstant: 1).isActive = true

    let categoryHeader = self.makeSectionHeader(
      title: "어떤 곳에 가고 싶나요?",
      hint: isReplay
        ? "저장한 방문 경로의 카테고리예요."
        : "가고 싶은 장소의 카테고리를 모두 골라주세요.",
      badgeLabel: self.categorySelectionLabel
    )

    let body = UIStackView(arrangedSubviews: [
      step, radiusHeader, self.radiusSlider, divider, categoryHeader, self.makeCategoryGrid(),
    ])
    body.axis = .vertical
    body.setCustomSpacing(6, after: step)
    body.setCustomSpacing(20, after: radiusHeader)
    body.setCustomSpacing(24, after: self.radiusSlider)
    body.setCustomSpacing(24, after: divider)
    body.setCustomSpacing(20, after: categoryHeader)
    return body
  }

  private func makeSectionHeader(title: String, hint: String, badgeLabel: UILabel) -> UIStackView {
    let heading = UILabel()
    heading.text = title
    heading.textColor = UIColor(named: "textPrimary")
    let font = UIFont(name: "Jua-Regular", size: 22)
      ?? .systemFont(ofSize: 22, weight: .bold)
    heading.font = UIFontMetrics(forTextStyle: .title2).scaledFont(for: font)
    heading.adjustsFontForContentSizeCategory = true
    heading.numberOfLines = 0
    heading.accessibilityTraits.insert(.header)
    heading.heightAnchor.constraint(greaterThanOrEqualToConstant: 30).isActive = true

    let description = UILabel()
    description.text = hint
    description.font = searchFont("Medium", size: 14, style: .subheadline)
    description.adjustsFontForContentSizeCategory = true
    description.textColor = UIColor(named: "textSecondary")
    description.numberOfLines = 0

    badgeLabel.font = searchFont("Bold", size: 12, style: .caption1)
    badgeLabel.adjustsFontForContentSizeCategory = true
    badgeLabel.textColor = UIColor(named: "textBrand")
    badgeLabel.translatesAutoresizingMaskIntoConstraints = false

    let badge = UIView()
    badge.backgroundColor = UIColor(named: "brandTint")
    badge.layer.cornerRadius = 10
    badge.addSubview(badgeLabel)
    NSLayoutConstraint.activate([
      badgeLabel.leadingAnchor.constraint(equalTo: badge.leadingAnchor, constant: 8),
      badgeLabel.trailingAnchor.constraint(equalTo: badge.trailingAnchor, constant: -8),
      badgeLabel.topAnchor.constraint(equalTo: badge.topAnchor, constant: 3),
      badgeLabel.bottomAnchor.constraint(equalTo: badge.bottomAnchor, constant: -3),
      badge.heightAnchor.constraint(greaterThanOrEqualToConstant: 22),
    ])
    badgeLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
    badgeLabel.setContentHuggingPriority(.required, for: .horizontal)
    description.setContentHuggingPriority(.defaultLow, for: .horizontal)
    let detail = UIStackView(arrangedSubviews: [description, badge])
    detail.spacing = 8
    detail.alignment = .center

    let header = UIStackView(arrangedSubviews: [heading, detail])
    header.axis = .vertical
    header.spacing = 2
    return header
  }

  private func makeCategoryGrid() -> UIStackView {
    self.categoryButtons = PlaceCategory.allCases.map { category in
      let button = SearchCategoryTile(category: category)
      button.isUserInteractionEnabled = self.savedPlan == nil
      button.addTarget(self, action: #selector(self.categoryButtonDidTap(_:)), for: .touchUpInside)
      return button
    }

    let grid = UIStackView()
    grid.axis = .vertical
    grid.spacing = 10
    let columns = 3
    for start in stride(from: 0, to: self.categoryButtons.count, by: columns) {
      let end = min(start + columns, self.categoryButtons.count)
      let tiles = self.categoryButtons[start..<end].map { $0 as UIView }
      let placeholders = (tiles.count..<columns).map { _ in UIView() }
      let row = UIStackView(arrangedSubviews: tiles + placeholders)
      row.distribution = .fillEqually
      row.spacing = 10
      if let tile = tiles.first {
        tile.heightAnchor.constraint(equalTo: tile.widthAnchor).isActive = true
      }
      grid.addArrangedSubview(row)
    }
    return grid
  }

  private func configureFooter() {
    self.locationStatusLabel.font = searchFont("Medium", size: 14, style: .subheadline)
    self.locationStatusLabel.adjustsFontForContentSizeCategory = true
    self.locationStatusLabel.textColor = UIColor(named: "textSecondary")
    self.locationStatusLabel.textAlignment = .center
    self.locationStatusLabel.numberOfLines = 0
    self.locationStatusLabel.isHidden = true

    self.retryLocationButton.tintColor = UIColor(named: "textBrand")
    self.retryLocationButton.setTitle("다시 시도", for: .normal)
    self.retryLocationButton.addTarget(
      self,
      action: #selector(self.retryLocationButtonDidTap),
      for: .touchUpInside
    )
    self.retryLocationButton.isHidden = true

    let nextTitle = UILabel()
    nextTitle.text = "다음"
    nextTitle.font = searchFont("Bold", size: 16, style: .body)
    nextTitle.adjustsFontForContentSizeCategory = true
    nextTitle.isAccessibilityElement = false
    nextTitle.translatesAutoresizingMaskIntoConstraints = false
    self.nextButton.addSubview(nextTitle)
    NSLayoutConstraint.activate([
      nextTitle.centerXAnchor.constraint(equalTo: self.nextButton.centerXAnchor),
      nextTitle.centerYAnchor.constraint(equalTo: self.nextButton.centerYAnchor),
      nextTitle.topAnchor.constraint(greaterThanOrEqualTo: self.nextButton.topAnchor, constant: 12),
    ])

    var configuration = UIButton.Configuration.prominentGlass()
    configuration.buttonSize = .large
    configuration.cornerStyle = .capsule
    self.nextButton.configuration = configuration
    self.nextButton.accessibilityLabel = "다음"
    self.nextButton.configurationUpdateHandler = { button in
      button.configuration?.baseBackgroundColor = UIColor(
        named: button.isEnabled ? "brandPrimary" : "backgroundDisabled"
      )
      nextTitle.textColor = UIColor(named: button.isEnabled ? "textOnBrand" : "textSecondary")
    }
    self.nextButton.addTarget(self, action: #selector(self.nextButtonDidTap), for: .touchUpInside)
  }

  // MARK: - Selection

  private func updateSelection() {
    if let radius = self.draft.radiusMeters {
      self.radiusSlider.selectRadius(radius)
      self.radiusSelectionLabel.text = "반경 \(radius / 1_000)km"
    } else if self.savedPlan != nil {
      self.radiusSelectionLabel.text = "거리 기록 없음"
    }
    let selectedCategories = self.draft.selectedCategories
    self.categorySelectionLabel.text = "\(selectedCategories.count)개 선택됨"
    for button in self.categoryButtons {
      button.isSelected = selectedCategories.contains(button.category)
    }
    self.updateNextButton()
  }

  private func updateNextButton() {
    self.nextButton.isEnabled = self.savedPlan != nil || (
      self.draft.origin != nil && self.draft.radiusMeters != nil
        && !self.draft.selectedCategories.isEmpty
    )
  }

  @objc private func radiusSliderDidChange() {
    guard self.savedPlan == nil else { return }
    self.draft.setRadius(self.radiusSlider.radius)
    self.updateSelection()
  }

  @objc private func categoryButtonDidTap(_ sender: SearchCategoryTile) {
    guard self.savedPlan == nil else { return }
    var categories = self.draft.selectedCategories
    if let index = categories.firstIndex(of: sender.category) {
      categories.remove(at: index)
    } else {
      categories.append(sender.category)
    }
    self.draft.setCategories(categories)
    self.updateSelection()
  }

  // MARK: - Location and navigation

  private func updateLocation(_ state: PlanningLocationService.State) {
    self.locationStatusLabel.isHidden = true
    self.retryLocationButton.isHidden = true

    if let plan = self.savedPlan, self.isCheckingReplayPermission {
      switch state {
      case .locating, .available:
        self.showSavedGuidance(plan: plan)
        return
      case .awaitingAuthorization, .denied, .failed:
        break
      }
    }

    switch state {
    case .awaitingAuthorization:
      self.draft.origin = nil
      self.locationStatusLabel.text = "위치 권한을 확인하는 중이에요."
      self.locationStatusLabel.isHidden = false
    case .locating:
      self.draft.origin = nil
      self.locationStatusLabel.text = "현재 위치를 확인하는 중이에요."
      self.locationStatusLabel.isHidden = false
    case .available(let coordinate):
      self.draft.origin = coordinate
      if let alert = self.permissionAlert, !alert.isBeingDismissed {
        self.permissionAlert = nil
        alert.dismiss(animated: true)
      }
    case .denied:
      self.draft.origin = nil
      self.showPermissionAlert()
    case .failed:
      self.draft.origin = nil
      self.retryLocationButton.setTitle("다시 시도", for: .normal)
      self.retryLocationButton.isHidden = false
      self.showLocationRetryAlert()
    }
    self.updateSelection()
  }

  private var canPresentLocationAlert: Bool {
    self.presentedViewController == nil
      && self.view.window != nil
      && !self.isOpeningSettings
      && !self.isMovingFromParent
      && !self.isShowingNextScreen
  }

  private func showPermissionAlert() {
    guard self.permissionAlert == nil,
          self.canPresentLocationAlert,
          let alert = SearchLocationPermissionAlert.make()
    else { return }

    alert.isForRouteGuidance = self.savedPlan != nil
    alert.onSettings = { [weak self, weak alert] in
      self?.isOpeningSettings = true
      alert?.dismiss(animated: true) { [weak self] in
        self?.permissionAlert = nil
        self?.openLocationSettings()
      }
    }
    self.permissionAlert = alert
    self.present(alert, animated: true)
  }

  private func showLocationRetryAlert() {
    guard self.canPresentLocationAlert else { return }

    let alert = UIAlertController(
      title: "위치를 다시 확인해 주세요",
      message: "아직 현재 위치를 받지 못했어요. 잠시 후 다시 시도해 주세요.",
      preferredStyle: .alert
    )
    alert.addAction(UIAlertAction(title: "닫기", style: .cancel))
    alert.addAction(UIAlertAction(title: "다시 시도", style: .default) { [weak self] _ in
      self?.locationService.refresh()
    })
    self.present(alert, animated: true)
  }

  private func openLocationSettings() {
    guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
    self.retryLocationButton.setTitle("위치 권한 다시 확인", for: .normal)
    self.retryLocationButton.isHidden = false
    UIApplication.shared.open(url) { [weak self] didOpen in
      guard !didOpen else { return }
      self?.isOpeningSettings = false
    }
  }

  @objc private func sceneDidActivate(_ notification: Notification) {
    guard let scene = notification.object as? UIScene,
          scene === self.viewIfLoaded?.window?.windowScene
    else { return }
    self.isOpeningSettings = false
    self.locationService.refresh()
  }

  @objc private func retryLocationButtonDidTap() {
    self.locationService.refresh()
  }

  @objc private func nextButtonDidTap() {
    if self.savedPlan != nil {
      guard !self.isShowingNextScreen, self.presentedViewController == nil else { return }
      self.isCheckingReplayPermission = true
      self.locationService.activate()
      return
    }
    self.showRecommendations()
  }

  private func showSavedGuidance(plan: RoutePlan) {
    guard !self.isShowingNextScreen,
          let navigation = self.navigationController,
          navigation.topViewController === self
    else { return }

    let storyboard = UIStoryboard(name: "RouteGuidance", bundle: nil)
    guard let guidance = storyboard.instantiateInitialViewController()
            as? RouteGuidanceViewController
    else { return }

    self.isShowingNextScreen = true
    self.isCheckingReplayPermission = false
    guidance.configure(plan: plan)
    guidance.hidesBottomBarWhenPushed = true
    navigation.setNavigationBarHidden(true, animated: false)
    navigation.pushViewController(guidance, animated: true)
  }

  private func showRecommendations() {
    guard self.nextButton.isEnabled,
          !self.isShowingNextScreen,
          !self.isMovingFromParent,
          let navigationController = self.navigationController,
          navigationController.topViewController === self
    else { return }

    let storyboard = UIStoryboard(name: "Recommendations", bundle: nil)
    guard let recommendations = storyboard.instantiateInitialViewController()
      as? RecommendationsViewController
    else { return }

    self.isShowingNextScreen = true
    recommendations.draft = self.draft
    recommendations.onDraftChange = { [weak self] draft in
      self?.draft = draft
    }
    recommendations.hidesBottomBarWhenPushed = true
    navigationController.pushViewController(recommendations, animated: true)
  }
}

// MARK: - Location permission alert

final class SearchLocationPermissionAlert: UIViewController {
  @IBOutlet private weak var closeButton: UIButton!

  static func make() -> SearchLocationPermissionAlert? {
    UIStoryboard(name: "SearchFilters", bundle: nil).instantiateViewController(
      withIdentifier: "SearchLocationPermissionAlert"
    ) as? SearchLocationPermissionAlert
  }

  var onSettings: (() -> Void)?
  var isForRouteGuidance = false

  private let heading = UILabel()
  private let message = UILabel()
  private let actions = UIStackView()

  override func viewDidLoad() {
    super.viewDidLoad()
    self.view.backgroundColor = UIColor(named: "overlayDim")
    self.view.accessibilityViewIsModal = true

    self.heading.text = "위치 권한이 필요해요"
    self.heading.font = searchFont("Bold", size: 17, style: .headline)
    self.heading.adjustsFontForContentSizeCategory = true
    self.heading.textAlignment = .center
    self.heading.numberOfLines = 0
    self.heading.textColor = UIColor(named: "textPrimary")
    self.heading.accessibilityTraits.insert(.header)

    self.message.font = searchFont("Medium", size: 14, style: .footnote)
    self.message.adjustsFontForContentSizeCategory = true
    self.message.numberOfLines = 0
    self.message.textColor = UIColor(named: "textPrimary")
    let purpose = self.isForRouteGuidance ? "경로를 안내" : "주변 장소를 추천"
    self.setMessage("""
      현재 위치 기준으로 \(purpose)하려면 위치 권한이 필요해요.
      설정 > 귤렁뚱땅 > 위치에서 위치 접근을 허용해 주세요.
      """)

    self.configureButton(
      self.closeButton,
      title: "닫기",
      background: "backgroundSubtle",
      text: "textPrimary"
    )
    self.closeButton.addAction(UIAction { [weak self] _ in
      self?.dismiss(animated: true)
    }, for: .touchUpInside)
    let settings = UIButton(type: .system)
    self.configureButton(
      settings,
      title: "설정으로 이동",
      background: "brandPrimary",
      text: "textOnBrand"
    )
    settings.addTarget(self, action: #selector(self.settingsDidTap), for: .touchUpInside)
    self.actions.addArrangedSubview(self.closeButton)
    self.actions.addArrangedSubview(settings)
    self.actions.distribution = .fillEqually
    self.actions.spacing = 8
    self.updateActionLayout()
    self.registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) {
      (alert: SearchLocationPermissionAlert, _: UITraitCollection) in
      alert.updateActionLayout()
    }

    let copy = UIStackView(arrangedSubviews: [self.heading, self.message])
    copy.axis = .vertical
    copy.spacing = 12
    copy.isLayoutMarginsRelativeArrangement = true
    copy.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)

    let content = UIStackView(arrangedSubviews: [copy, self.actions])
    content.axis = .vertical
    content.spacing = 24
    content.isLayoutMarginsRelativeArrangement = true
    content.directionalLayoutMargins = NSDirectionalEdgeInsets(
      top: 24,
      leading: 14,
      bottom: 14,
      trailing: 14
    )

    let effect = UIGlassEffect(style: .regular)
    let panel = UIVisualEffectView(effect: effect)
    panel.contentView.backgroundColor = UIColor(named: "backgroundSurface")?.withAlphaComponent(0.30)
    panel.layer.cornerRadius = 32
    panel.layer.masksToBounds = true
    let scrollView = UIScrollView()
    scrollView.contentInsetAdjustmentBehavior = .never
    self.view.addSubview(panel)
    panel.contentView.addSubview(scrollView)
    scrollView.addSubview(content)
    for subview in [panel, scrollView, content] {
      subview.translatesAutoresizingMaskIntoConstraints = false
    }

    let safe = self.view.safeAreaLayoutGuide
    let width = panel.widthAnchor.constraint(equalToConstant: 300)
    width.priority = .defaultHigh
    let naturalHeight = scrollView.frameLayoutGuide.heightAnchor.constraint(
      equalTo: scrollView.contentLayoutGuide.heightAnchor
    )
    naturalHeight.priority = .defaultHigh
    NSLayoutConstraint.activate([
      width,
      panel.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
      panel.centerYAnchor.constraint(equalTo: safe.centerYAnchor, constant: 3),
      panel.widthAnchor.constraint(lessThanOrEqualTo: safe.widthAnchor, constant: -32),
      panel.heightAnchor.constraint(lessThanOrEqualTo: safe.heightAnchor, constant: -32),
      scrollView.topAnchor.constraint(equalTo: panel.contentView.topAnchor),
      scrollView.bottomAnchor.constraint(equalTo: panel.contentView.bottomAnchor),
      scrollView.leadingAnchor.constraint(equalTo: panel.contentView.leadingAnchor),
      scrollView.trailingAnchor.constraint(equalTo: panel.contentView.trailingAnchor),
      naturalHeight,
      content.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
      content.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
      content.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
      content.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
      content.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
    ])
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    UIAccessibility.post(notification: .screenChanged, argument: self.heading)
    Task { [weak self] in
      let servicesEnabled = await Task.detached(priority: .userInitiated) {
        CLLocationManager.locationServicesEnabled()
      }.value
      if !servicesEnabled {
        self?.showDeviceLocationInstructions()
      }
    }
  }

  override func accessibilityPerformEscape() -> Bool {
    self.closeButton.sendActions(for: .touchUpInside)
    return true
  }

  private func showDeviceLocationInstructions() {
    self.loadViewIfNeeded()
    let purpose = self.isForRouteGuidance ? "경로를 안내" : "주변 장소를 추천"
    self.setMessage("""
      현재 위치 기준으로 \(purpose)하려면 위치 서비스가 필요해요.
      설정 > 개인정보 보호 및 보안 > 위치 서비스에서 켜 주세요.
      """)
  }

  private func setMessage(_ text: String) {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    paragraph.lineBreakMode = .byCharWrapping
    paragraph.lineSpacing = 3
    self.message.attributedText = NSAttributedString(
      string: text,
      attributes: [.paragraphStyle: paragraph]
    )
  }

  private func updateActionLayout() {
    self.actions.axis = self.traitCollection.preferredContentSizeCategory.isAccessibilityCategory
      ? .vertical : .horizontal
  }

  private func configureButton(
    _ button: UIButton,
    title: String,
    background: String,
    text: String
  ) {
    var configuration = UIButton.Configuration.filled()
    configuration.title = title
    configuration.titleAlignment = .center
    configuration.cornerStyle = .capsule
    configuration.titleLineBreakMode = .byWordWrapping
    configuration.contentInsets = .init(top: 10, leading: 8, bottom: 10, trailing: 8)
    configuration.baseBackgroundColor = UIColor(named: background)
    configuration.baseForegroundColor = UIColor(named: text)
    configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer {
      attributes in
      var attributes = attributes
      attributes.font = searchFont("Bold", size: 15, style: .subheadline)
      return attributes
    }

    button.configuration = configuration
    button.isExclusiveTouch = true
    button.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true
  }

  @objc private func settingsDidTap() {
    self.onSettings?()
  }
}

// MARK: - Category tile

private final class SearchCategoryTile: UIButton {
  let category: PlaceCategory
  private let nameLabel = UILabel()

  override var isSelected: Bool {
    didSet { self.updateColors() }
  }

  init(category: PlaceCategory) {
    self.category = category
    super.init(frame: .zero)

    let name: String
    let emoji: String
    switch category {
    case .restaurant: (name, emoji) = ("식당", "🍽️")
    case .cafe: (name, emoji) = ("카페", "☕️")
    case .nature: (name, emoji) = ("자연/힐링", "🌿")
    case .activity: (name, emoji) = ("액티비티", "⛵️")
    case .culture: (name, emoji) = ("체험/문화", "🗿")
    }

    let icon = UILabel()
    icon.text = emoji
    icon.textAlignment = .center
    icon.font = .systemFont(ofSize: 40)
    icon.heightAnchor.constraint(equalToConstant: 40).isActive = true
    self.nameLabel.text = name
    self.nameLabel.textAlignment = .center
    self.nameLabel.font = searchFont("ExtraBold", size: 15, style: .subheadline)
    self.nameLabel.adjustsFontForContentSizeCategory = true
    self.nameLabel.adjustsFontSizeToFitWidth = true
    self.nameLabel.minimumScaleFactor = 0.6

    let content = UIStackView(arrangedSubviews: [icon, self.nameLabel])
    content.axis = .vertical
    content.spacing = 8
    content.isUserInteractionEnabled = false
    content.translatesAutoresizingMaskIntoConstraints = false
    self.addSubview(content)
    NSLayoutConstraint.activate([
      content.leadingAnchor.constraint(equalTo: self.leadingAnchor, constant: 4),
      content.trailingAnchor.constraint(equalTo: self.trailingAnchor, constant: -4),
      content.centerYAnchor.constraint(equalTo: self.centerYAnchor),
    ])

    self.accessibilityLabel = name
    self.layer.cornerRadius = 24
    self.layer.shadowColor = UIColor(red: 31 / 255, green: 26 / 255, blue: 26 / 255, alpha: 1)
      .cgColor
    self.layer.shadowOpacity = 0.10
    self.layer.shadowOffset = CGSize(width: 0, height: 4)
    self.layer.shadowRadius = 6
    self.updateColors()
  }

  required init?(coder: NSCoder) {
    nil
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    self.layer.shadowPath = UIBezierPath(roundedRect: self.bounds, cornerRadius: 24).cgPath
  }

  private func updateColors() {
    self.backgroundColor = UIColor(named: self.isSelected ? "brandPrimary" : "backgroundSurface")
    self.nameLabel.textColor = UIColor(named: self.isSelected ? "textOnBrand" : "textPrimary")
    if self.isSelected {
      self.accessibilityTraits.insert(.selected)
    } else {
      self.accessibilityTraits.remove(.selected)
    }
  }
}

// MARK: - Distance slider

private final class SearchRadiusSlider: UIControl {
  private static let radii = PlanningDraft.availableRadiiMeters
  private let track = UIView()
  private let fill = UIView()
  private let thumb = UIVisualEffectView(effect: UIGlassEffect(style: .regular))
  private let activeTick = UIImage(named: "SearchFiltersActiveTick")
  private let inactiveTick = UIImage(named: "SearchFiltersInactiveTick")?
    .withRenderingMode(.alwaysTemplate)
  private let labels = SearchRadiusSlider.radii.map { radius in
    let label = UILabel()
    label.text = "\(radius / 1_000)km"
    label.textAlignment = .center
    label.adjustsFontForContentSizeCategory = true
    label.adjustsFontSizeToFitWidth = true
    label.minimumScaleFactor = 0.6
    return label
  }
  private let ticks = SearchRadiusSlider.radii.map { _ in UIImageView() }
  private var index = 0

  var radius: Int { Self.radii[self.index] }

  init() {
    super.init(frame: .zero)
    self.track.backgroundColor = UIColor(named: "backgroundDisabled")
    self.fill.backgroundColor = UIColor(named: "brandPrimary")
    self.track.layer.cornerRadius = 3
    self.fill.layer.cornerRadius = 3
    self.thumb.cornerConfiguration = .capsule()
    for subview in [self.track, self.fill] + self.ticks + self.labels + [self.thumb] {
      subview.isUserInteractionEnabled = false
      self.addSubview(subview)
    }
    self.isAccessibilityElement = true
    self.accessibilityLabel = "탐색 거리"
    self.accessibilityTraits = .adjustable
    self.registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) {
      (slider: SearchRadiusSlider, _: UITraitCollection) in
      slider.invalidateIntrinsicContentSize()
      slider.setNeedsLayout()
    }
    self.updateAppearance()
  }

  required init?(coder: NSCoder) {
    nil
  }

  override var intrinsicContentSize: CGSize {
    CGSize(width: UIView.noIntrinsicMetric, height: 38 + max(26, self.labels[0].font.lineHeight))
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let start: CGFloat = 14
    let length = max(0, self.bounds.width - start * 2)
    let interval = length / CGFloat(Self.radii.count - 1)
    let thumbCenter = start + interval * CGFloat(self.index)
    self.track.frame = CGRect(x: start, y: 13, width: length, height: 6)
    self.fill.frame = CGRect(x: start, y: 13, width: thumbCenter - start, height: 6)
    self.thumb.frame = CGRect(x: thumbCenter - 20, y: 2, width: 40, height: 28)
    for index in self.labels.indices {
      let center = start + interval * CGFloat(index)
      self.ticks[index].frame = CGRect(x: center - 2, y: 14, width: 4, height: 4)
      let label = self.labels[index]
      let width = min(interval, label.intrinsicContentSize.width.rounded(.up))
      let x = max(0, min(center - width / 2, self.bounds.width - width))
      label.frame = CGRect(x: x, y: 38, width: width, height: self.bounds.height - 38)
    }
  }

  func selectRadius(_ radius: Int) {
    guard let index = Self.radii.firstIndex(of: radius), index != self.index else { return }
    self.index = index
    self.updateAppearance()
  }

  override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
    self.trackTouch(at: touch.location(in: self).x)
    return true
  }

  override func continueTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
    self.trackTouch(at: touch.location(in: self).x)
    return true
  }

  override func accessibilityIncrement() {
    self.selectStep(self.index + 1)
  }

  override func accessibilityDecrement() {
    self.selectStep(self.index - 1)
  }

  private func trackTouch(at x: CGFloat) {
    let fraction = (x - 14) / max(1, self.bounds.width - 28)
    self.selectStep(Int((fraction * CGFloat(Self.radii.count - 1)).rounded()))
  }

  private func selectStep(_ step: Int) {
    let index = max(0, min(step, Self.radii.count - 1))
    guard index != self.index else { return }
    self.index = index
    self.updateAppearance()
    self.sendActions(for: .valueChanged)
  }

  private func updateAppearance() {
    self.accessibilityValue = "\(self.radius / 1_000)킬로미터"
    for index in self.labels.indices {
      let isSelected = index == self.index
      self.labels[index].font = searchFont(
        isSelected ? "ExtraBold" : "Medium",
        size: isSelected ? 15 : 14,
        style: .subheadline
      )
      self.labels[index].textColor = UIColor(named: isSelected ? "brandPrimary" : "textSecondary")
      self.ticks[index].image = index <= self.index ? self.activeTick : self.inactiveTick
      self.ticks[index].tintColor = UIColor(named: "iconPrimary")
    }
    self.setNeedsLayout()
  }
}

private func searchFont(_ weight: String, size: CGFloat, style: UIFont.TextStyle) -> UIFont {
  let font = UIFont(name: "AppleSDGothicNeo-\(weight)", size: size)
    ?? UIFont.systemFont(ofSize: size, weight: weight == "ExtraBold" ? .heavy : .regular)
  return UIFontMetrics(forTextStyle: style).scaledFont(for: font)
}
