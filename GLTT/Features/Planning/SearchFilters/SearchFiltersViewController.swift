import CoreLocation
import UIKit

final class SearchFiltersViewController: UIViewController {
  private enum Layout {
    static let horizontalInset: CGFloat = 20
    static let toolbarHeight: CGFloat = 44
    static let progressHeight: CGFloat = 4
    static let categorySpacing: CGFloat = 10
    static let categoryTileHeight: CGFloat = 114
    static let nextButtonHeight: CGFloat = 56
  }

  fileprivate enum Color {
    static let brand = UIColor(red: 1, green: 138 / 255, blue: 31 / 255, alpha: 1)
    static let canvas = UIColor { traits in
      traits.userInterfaceStyle == .dark
        ? UIColor(red: 31 / 255, green: 30 / 255, blue: 34 / 255, alpha: 1)
        : UIColor(red: 1, green: 250 / 255, blue: 243 / 255, alpha: 1)
    }
    static let surface = UIColor { traits in
      traits.userInterfaceStyle == .dark ? .secondarySystemBackground : .white
    }
    static let disabledBackground = UIColor { traits in
      traits.userInterfaceStyle == .dark
        ? UIColor(red: 57 / 255, green: 55 / 255, blue: 61 / 255, alpha: 1)
        : UIColor(red: 242 / 255, green: 240 / 255, blue: 238 / 255, alpha: 1)
    }
    static let selectedDistanceText = UIColor { traits in
      traits.userInterfaceStyle == .dark
        ? UIColor(red: 1, green: 174 / 255, blue: 92 / 255, alpha: 1)
        : UIColor(red: 168 / 255, green: 71 / 255, blue: 0, alpha: 1)
    }
  }

  private enum Asset {
    static let back = "PLNBackIcon"
    static let restaurant = "PLNRestaurantIcon"
    static let cafe = "PLNCafeIcon"
    static let nature = "PLNNatureIcon"
    static let activity = "PLNActivityIcon"
    static let culture = "PLNCultureIcon"
  }

  private let categoryButtons = PlaceCategory.allCases.indices.map { index in
    let button = UIButton(type: .system)
    button.tag = index
    return button
  }
  private let distanceSlider = DistanceSliderControl(
    radiiMeters: PlanningDraft.availableRadiiMeters
  )
  private let nextButton = UIButton(type: .system)

  private var planningDraft = PlanningDraft()
  private var selectedRadius: Int?
  private var selectedCategories: Set<PlaceCategory> = []
  private var locationProvider: any LocationProviding = LocationService()
  private var locationTask: Task<Void, Never>?
  private var isShowingPermissionAlert = false

  func configure(
    draft: PlanningDraft,
    locationProvider: (any LocationProviding)? = nil
  ) {
    self.planningDraft = draft
    self.selectedRadius = draft.radiusMeters
    self.selectedCategories = Set(draft.selectedCategories)
    self.locationProvider = locationProvider ?? LocationService()
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    if self.selectedRadius == nil,
       PlanningDraft.availableRadiiMeters.contains(5_000) {
      self.selectedRadius = 5_000
    }
    self.configureButtons()
    self.configureViewHierarchy()
    self.renderSelection()
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(self.applicationDidBecomeActive),
      name: UIApplication.didBecomeActiveNotification,
      object: nil
    )
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    self.navigationController?.setNavigationBarHidden(true, animated: false)
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    self.prepareCurrentLocation()
  }

  deinit {
    self.locationTask?.cancel()
    NotificationCenter.default.removeObserver(self)
  }

  @objc private func backButtonDidTap(_ sender: UIButton) {
    AppNavigator.shared.returnToHome(from: self)
  }

  @objc private func distanceSliderDidChange(_ sender: DistanceSliderControl) {
    self.selectedRadius = sender.selectedRadius
    self.renderSelection()
  }

  @objc private func categoryButtonDidTap(_ sender: UIButton) {
    guard PlaceCategory.allCases.indices.contains(sender.tag) else { return }
    let category = PlaceCategory.allCases[sender.tag]
    if self.selectedCategories.contains(category) {
      self.selectedCategories.remove(category)
    } else {
      self.selectedCategories.insert(category)
    }
    self.renderSelection()
  }

  @objc private func nextButtonDidTap(_ sender: UIButton) {
    guard let selectedRadius,
          !self.selectedCategories.isEmpty
    else {
      return
    }

    guard self.planningDraft.origin != nil else {
      self.prepareCurrentLocation()
      return
    }

    self.planningDraft.setRadius(selectedRadius)
    let orderedCategories = PlaceCategory.allCases.filter(self.selectedCategories.contains)
    self.planningDraft.setCategories(orderedCategories)
    AppNavigator.shared.showRecommendations(from: self, draft: self.planningDraft)
  }

  @objc private func applicationDidBecomeActive() {
    guard self.isViewLoaded, self.view.window != nil else { return }
    self.prepareCurrentLocation()
  }

  private func configureViewHierarchy() {
    self.view.backgroundColor = Color.canvas

    let toolbar = self.makeToolbar()
    let progressView = self.makeProgressView()
    let radiusCopy = self.makeCopyStack(
      title: "얼마나 멀리 가볼까요?",
      subtitle: "현재 위치에서 탐색할 범위를 하나 선택해 주세요."
    )
    let categoryCopy = self.makeCopyStack(
      title: "어떤 곳에 가고 싶나요?",
      subtitle: "가고 싶은 장소의 카테고리를 모두 골라주세요. "
        + "(중복 선택 가능)"
    )
    let categoryGrid = self.makeCategoryGrid()

    self.distanceSlider.addTarget(
      self,
      action: #selector(self.distanceSliderDidChange(_:)),
      for: .valueChanged
    )
    self.distanceSlider.heightAnchor.constraint(equalToConstant: 64).isActive = true

    let contentStack = UIStackView(
      arrangedSubviews: [radiusCopy, self.distanceSlider, categoryCopy, categoryGrid]
    )
    contentStack.axis = .vertical
    contentStack.spacing = 0
    contentStack.setCustomSpacing(47, after: radiusCopy)
    contentStack.setCustomSpacing(36, after: self.distanceSlider)
    contentStack.setCustomSpacing(16, after: categoryCopy)
    contentStack.translatesAutoresizingMaskIntoConstraints = false

    let scrollView = UIScrollView()
    scrollView.alwaysBounceVertical = true
    scrollView.showsVerticalScrollIndicator = false
    scrollView.backgroundColor = Color.canvas
    scrollView.translatesAutoresizingMaskIntoConstraints = false
    scrollView.addSubview(contentStack)

    toolbar.translatesAutoresizingMaskIntoConstraints = false
    progressView.translatesAutoresizingMaskIntoConstraints = false
    self.nextButton.translatesAutoresizingMaskIntoConstraints = false
    self.view.addSubview(toolbar)
    self.view.addSubview(progressView)
    self.view.addSubview(scrollView)
    self.view.addSubview(self.nextButton)

    let safeArea = self.view.safeAreaLayoutGuide
    NSLayoutConstraint.activate([
      toolbar.topAnchor.constraint(equalTo: safeArea.topAnchor, constant: 2),
      toolbar.leadingAnchor.constraint(equalTo: self.view.leadingAnchor, constant: 16),
      toolbar.trailingAnchor.constraint(equalTo: self.view.trailingAnchor, constant: -16),
      toolbar.heightAnchor.constraint(equalToConstant: Layout.toolbarHeight),
      progressView.topAnchor.constraint(equalTo: toolbar.bottomAnchor, constant: 14),
      progressView.leadingAnchor.constraint(equalTo: self.view.leadingAnchor, constant: 24),
      progressView.trailingAnchor.constraint(equalTo: self.view.trailingAnchor, constant: -24),
      progressView.heightAnchor.constraint(equalToConstant: Layout.progressHeight),
      scrollView.topAnchor.constraint(equalTo: progressView.bottomAnchor, constant: 20),
      scrollView.leadingAnchor.constraint(equalTo: self.view.leadingAnchor),
      scrollView.trailingAnchor.constraint(equalTo: self.view.trailingAnchor),
      scrollView.bottomAnchor.constraint(equalTo: self.nextButton.topAnchor, constant: -16),
      contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
      contentStack.leadingAnchor.constraint(
        equalTo: scrollView.contentLayoutGuide.leadingAnchor,
        constant: Layout.horizontalInset
      ),
      contentStack.trailingAnchor.constraint(
        equalTo: scrollView.contentLayoutGuide.trailingAnchor,
        constant: -Layout.horizontalInset
      ),
      contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
      contentStack.widthAnchor.constraint(
        equalTo: scrollView.frameLayoutGuide.widthAnchor,
        constant: -(Layout.horizontalInset * 2)
      ),
      self.nextButton.leadingAnchor.constraint(equalTo: self.view.leadingAnchor, constant: 16),
      self.nextButton.trailingAnchor.constraint(equalTo: self.view.trailingAnchor, constant: -16),
      self.nextButton.bottomAnchor.constraint(equalTo: safeArea.bottomAnchor, constant: 4),
      self.nextButton.heightAnchor.constraint(equalToConstant: Layout.nextButtonHeight)
    ])
  }

  private func makeToolbar() -> UIView {
    let toolbar = UIView()

    let backButton = UIButton(type: .system)
    var backConfiguration = UIButton.Configuration.glass()
    backConfiguration.image = UIImage(named: Asset.back)
    backConfiguration.baseForegroundColor = .label
    backConfiguration.contentInsets = .zero
    backButton.configuration = backConfiguration
    backButton.accessibilityLabel = "홈으로 돌아가기"
    backButton.translatesAutoresizingMaskIntoConstraints = false
    backButton.addTarget(
      self,
      action: #selector(self.backButtonDidTap(_:)),
      for: .touchUpInside
    )

    let titleLabel = UILabel()
    titleLabel.text = "거리 및 카테고리 선택"
    titleLabel.font = self.scaledSystemFont(size: 17, weight: .medium, style: .headline)
    titleLabel.adjustsFontForContentSizeCategory = true
    titleLabel.textColor = .label
    titleLabel.textAlignment = .center
    titleLabel.translatesAutoresizingMaskIntoConstraints = false

    toolbar.addSubview(backButton)
    toolbar.addSubview(titleLabel)
    NSLayoutConstraint.activate([
      backButton.topAnchor.constraint(equalTo: toolbar.topAnchor),
      backButton.leadingAnchor.constraint(equalTo: toolbar.leadingAnchor),
      backButton.widthAnchor.constraint(equalToConstant: Layout.toolbarHeight),
      backButton.heightAnchor.constraint(equalToConstant: Layout.toolbarHeight),
      titleLabel.centerXAnchor.constraint(equalTo: toolbar.centerXAnchor),
      titleLabel.centerYAnchor.constraint(equalTo: toolbar.centerYAnchor),
      titleLabel.leadingAnchor.constraint(
        greaterThanOrEqualTo: backButton.trailingAnchor,
        constant: 8
      ),
      titleLabel.trailingAnchor.constraint(
        lessThanOrEqualTo: toolbar.trailingAnchor,
        constant: -52
      )
    ])
    return toolbar
  }

  private func makeProgressView() -> UIStackView {
    let segments = (0..<4).map { index in
      let segment = UIView()
      segment.backgroundColor = index == 0 ? Color.brand : Color.disabledBackground
      segment.layer.cornerRadius = Layout.progressHeight / 2
      return segment
    }
    let stackView = UIStackView(arrangedSubviews: segments)
    stackView.distribution = .fillEqually
    stackView.spacing = 6
    stackView.accessibilityLabel = "일정 만들기 진행 단계"
    stackView.accessibilityValue = "1단계 / 4단계"
    return stackView
  }

  private func makeCopyStack(title: String, subtitle: String) -> UIStackView {
    let titleLabel = UILabel()
    titleLabel.text = title
    titleLabel.font = self.scaledCustomFont(
      name: "Jua-Regular",
      size: 22,
      fallbackWeight: .regular,
      style: .title2
    )
    titleLabel.adjustsFontForContentSizeCategory = true
    titleLabel.textColor = .label

    let subtitleLabel = UILabel()
    subtitleLabel.text = subtitle
    subtitleLabel.font = self.scaledSystemFont(size: 14, weight: .medium, style: .callout)
    subtitleLabel.adjustsFontForContentSizeCategory = true
    subtitleLabel.textColor = .secondaryLabel
    subtitleLabel.numberOfLines = 0

    let stackView = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
    stackView.axis = .vertical
    stackView.alignment = .fill
    stackView.spacing = 6
    return stackView
  }

  private func makeCategoryGrid() -> UIStackView {
    let firstRow = UIStackView(arrangedSubviews: Array(self.categoryButtons.prefix(3)))
    firstRow.distribution = .fillEqually
    firstRow.spacing = Layout.categorySpacing

    let spacer = UIView()
    spacer.isUserInteractionEnabled = false
    let secondRow = UIStackView(
      arrangedSubviews: Array(self.categoryButtons.suffix(2)) + [spacer]
    )
    secondRow.distribution = .fillEqually
    secondRow.spacing = Layout.categorySpacing

    firstRow.heightAnchor.constraint(equalToConstant: Layout.categoryTileHeight).isActive = true
    secondRow.heightAnchor.constraint(equalToConstant: Layout.categoryTileHeight).isActive = true

    let grid = UIStackView(arrangedSubviews: [firstRow, secondRow])
    grid.axis = .vertical
    grid.spacing = Layout.categorySpacing
    return grid
  }

  private func configureButtons() {
    for button in self.categoryButtons {
      guard PlaceCategory.allCases.indices.contains(button.tag) else { continue }
      let category = PlaceCategory.allCases[button.tag]
      var configuration = UIButton.Configuration.plain()
      configuration.title = category.displayName
      configuration.image = UIImage(named: self.assetName(for: category))
      configuration.imagePlacement = .top
      configuration.imagePadding = 10
      configuration.contentInsets = .init(top: 18, leading: 4, bottom: 18, trailing: 4)
      configuration.background.cornerRadius = 24
      configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer {
        [weak self] incoming in
        var outgoing = incoming
        outgoing.font = self?.scaledCustomFont(
          name: "Pretendard-Bold",
          size: 15,
          fallbackWeight: .bold,
          style: .body
        )
        return outgoing
      }
      button.configuration = configuration
      button.layer.cornerRadius = 24
      button.accessibilityLabel = category.displayName
      button.addTarget(
        self,
        action: #selector(self.categoryButtonDidTap(_:)),
        for: .touchUpInside
      )
    }

    var nextConfiguration = UIButton.Configuration.prominentGlass()
    nextConfiguration.title = "다음"
    nextConfiguration.baseBackgroundColor = Color.brand
    nextConfiguration.baseForegroundColor = .white
    nextConfiguration.cornerStyle = .capsule
    nextConfiguration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer {
      [weak self] incoming in
      var outgoing = incoming
      outgoing.font = self?.scaledCustomFont(
        name: "Pretendard-Bold",
        size: 16,
        fallbackWeight: .bold,
        style: .headline
      )
      return outgoing
    }
    self.nextButton.configuration = nextConfiguration
    self.nextButton.accessibilityHint = "선택한 조건으로 장소 추천을 시작합니다"
    self.nextButton.addTarget(
      self,
      action: #selector(self.nextButtonDidTap(_:)),
      for: .touchUpInside
    )
  }

  private func renderSelection() {
    if let selectedRadius {
      self.distanceSlider.setSelectedRadius(selectedRadius)
    }

    for button in self.categoryButtons {
      guard PlaceCategory.allCases.indices.contains(button.tag) else { continue }
      let category = PlaceCategory.allCases[button.tag]
      self.renderCategoryButton(
        button,
        isSelected: self.selectedCategories.contains(category)
      )
    }

    self.nextButton.isEnabled = self.selectedRadius != nil
      && !self.selectedCategories.isEmpty
  }

  private func renderCategoryButton(_ button: UIButton, isSelected: Bool) {
    guard var configuration = button.configuration else { return }
    configuration.baseForegroundColor = isSelected ? .white : Color.brand
    configuration.background.backgroundColor = isSelected ? Color.brand : Color.surface
    configuration.background.strokeColor = isSelected ? .clear : Color.disabledBackground
    configuration.background.strokeWidth = isSelected ? 0 : 1
    button.configuration = configuration
    button.layer.shadowColor = UIColor.black.cgColor
    button.layer.shadowOpacity = isSelected ? 0.10 : 0.06
    button.layer.shadowOffset = CGSize(width: 0, height: isSelected ? 8 : 4)
    button.layer.shadowRadius = isSelected ? 12 : 6
    button.accessibilityValue = isSelected ? "선택됨" : "선택 안 됨"
  }

  private func assetName(for category: PlaceCategory) -> String {
    switch category {
    case .restaurant: Asset.restaurant
    case .cafe: Asset.cafe
    case .nature: Asset.nature
    case .activity: Asset.activity
    case .culture: Asset.culture
    }
  }

  private func scaledCustomFont(
    name: String,
    size: CGFloat,
    fallbackWeight: UIFont.Weight,
    style: UIFont.TextStyle
  ) -> UIFont {
    let font = UIFont(name: name, size: size) ?? .systemFont(ofSize: size, weight: fallbackWeight)
    return UIFontMetrics(forTextStyle: style).scaledFont(for: font)
  }

  private func scaledSystemFont(
    size: CGFloat,
    weight: UIFont.Weight,
    style: UIFont.TextStyle
  ) -> UIFont {
    let font = UIFont.systemFont(ofSize: size, weight: weight)
    return UIFontMetrics(forTextStyle: style).scaledFont(for: font)
  }

  private func prepareCurrentLocation() {
    guard self.locationTask == nil, self.planningDraft.origin == nil else { return }
    self.locationTask = Task { [weak self] in
      guard let self else { return }
      defer { self.locationTask = nil }
      do {
        self.planningDraft.origin = try await self.locationProvider.requestCurrentCoordinate()
        self.renderSelection()
      } catch is CancellationError {
        return
      } catch LocationServiceError.authorizationDenied {
        self.showPermissionAlertIfNeeded()
      } catch LocationServiceError.authorizationRestricted {
        self.showPermissionAlertIfNeeded()
      } catch {
        self.showLocationErrorAlert()
      }
    }
  }

  private func showPermissionAlertIfNeeded() {
    guard !self.isShowingPermissionAlert, self.presentedViewController == nil else { return }
    self.isShowingPermissionAlert = true
    let alert = UIAlertController(
      title: "위치 권한이 필요해요",
      message: "현재 위치 기준으로 주변 장소를 추천하려면 위치 권한이 "
        + "필요해요.\n"
        + "설정 > 귤렁뚱땅 > 위치에서 위치 접근을 허용해 주세요.",
      preferredStyle: .alert
    )
    let closeAction = UIAlertAction(title: "닫기", style: .cancel) { [weak self] _ in
      guard let self else { return }
      self.isShowingPermissionAlert = false
      AppNavigator.shared.returnToHome(from: self)
    }
    let settingsAction = UIAlertAction(title: "설정으로 이동", style: .default) { [weak self] _ in
      self?.isShowingPermissionAlert = false
      guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
      UIApplication.shared.open(url)
    }
    alert.addAction(closeAction)
    alert.addAction(settingsAction)
    alert.preferredAction = settingsAction
    alert.view.tintColor = Color.brand
    self.present(alert, animated: true)
  }

  private func showLocationErrorAlert() {
    guard self.presentedViewController == nil else { return }
    let alert = UIAlertController(
      title: "현재 위치를 확인할 수 없어요",
      message: "잠시 후 다시 시도해 주세요.",
      preferredStyle: .alert
    )
    alert.addAction(UIAlertAction(title: "다시 시도", style: .default) { [weak self] _ in
      self?.prepareCurrentLocation()
    })
    alert.addAction(UIAlertAction(title: "닫기", style: .cancel))
    self.present(alert, animated: true)
  }
}

private final class DistanceSliderControl: UIControl {
  private enum Layout {
    static let sliderHeight: CGFloat = 32
    static let tickSize: CGFloat = 4
    static let trackInset: CGFloat = 14
    static let labelTop: CGFloat = 38
    static let labelHeight: CGFloat = 22
    static let labelWidth: CGFloat = 52
  }

  private let radiiMeters: [Int]
  private let slider = UISlider()
  private var tickViews: [UIImageView] = []
  private var labels: [UILabel] = []

  var selectedRadius: Int {
    let index = min(max(Int(self.slider.value.rounded()), 0), self.radiiMeters.count - 1)
    return self.radiiMeters[index]
  }

  init(radiiMeters: [Int]) {
    self.radiiMeters = radiiMeters
    super.init(frame: .zero)
    self.configure()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    self.slider.frame = CGRect(x: 0, y: 0, width: self.bounds.width, height: Layout.sliderHeight)

    let availableWidth = max(self.bounds.width - (Layout.trackInset * 2), 0)
    let intervalCount = max(self.radiiMeters.count - 1, 1)
    for index in self.radiiMeters.indices {
      let progress = CGFloat(index) / CGFloat(intervalCount)
      let centerX = Layout.trackInset + (availableWidth * progress)
      self.tickViews[index].frame = CGRect(
        x: centerX - (Layout.tickSize / 2),
        y: (Layout.sliderHeight / 2) - (Layout.tickSize / 2),
        width: Layout.tickSize,
        height: Layout.tickSize
      )

      let labelX = min(
        max(centerX - (Layout.labelWidth / 2), 0),
        self.bounds.width - Layout.labelWidth
      )
      self.labels[index].frame = CGRect(
        x: labelX,
        y: Layout.labelTop,
        width: Layout.labelWidth,
        height: Layout.labelHeight
      )
      if index == 0 {
        self.labels[index].textAlignment = .left
      } else if index == self.radiiMeters.count - 1 {
        self.labels[index].textAlignment = .right
      } else {
        self.labels[index].textAlignment = .center
      }
    }
  }

  func setSelectedRadius(_ radius: Int) {
    guard let index = self.radiiMeters.firstIndex(of: radius) else { return }
    self.slider.setValue(Float(index), animated: false)
    self.updateAppearance(selectedIndex: index)
  }

  @objc private func sliderValueDidChange(_ sender: UISlider) {
    let index = min(max(Int(sender.value.rounded()), 0), self.radiiMeters.count - 1)
    sender.setValue(Float(index), animated: false)
    self.updateAppearance(selectedIndex: index)
    self.sendActions(for: .valueChanged)
  }

  private func configure() {
    self.slider.minimumValue = 0
    self.slider.maximumValue = Float(max(self.radiiMeters.count - 1, 0))
    self.slider.minimumTrackTintColor = SearchFiltersViewController.Color.brand
    self.slider.maximumTrackTintColor = SearchFiltersViewController.Color.disabledBackground
    self.slider.accessibilityLabel = "탐색 범위"
    self.slider.addTarget(
      self,
      action: #selector(self.sliderValueDidChange(_:)),
      for: .valueChanged
    )
    self.addSubview(self.slider)

    for radius in self.radiiMeters {
      let tickView = UIImageView()
      tickView.contentMode = .scaleAspectFit
      tickView.isUserInteractionEnabled = false
      self.tickViews.append(tickView)
      self.addSubview(tickView)

      let label = UILabel()
      label.text = "\(radius / 1_000)km"
      label.adjustsFontForContentSizeCategory = true
      self.labels.append(label)
      self.addSubview(label)
    }
  }

  private func updateAppearance(selectedIndex: Int) {
    for index in self.radiiMeters.indices {
      let isSelected = index == selectedIndex
      let isActive = index <= selectedIndex
      self.tickViews[index].image = UIImage(
        named: isActive ? "PLNDistanceTickActive" : "PLNDistanceTickInactive"
      )
      self.labels[index].font = self.scaledFont(
        size: isSelected ? 15 : 14,
        weight: isSelected ? .bold : .medium,
        style: isSelected ? .body : .callout
      )
      self.labels[index].textColor = isSelected
        ? SearchFiltersViewController.Color.selectedDistanceText
        : .secondaryLabel
    }
    self.slider.accessibilityValue = "\(self.radiiMeters[selectedIndex] / 1_000)km"
  }

  private func scaledFont(
    size: CGFloat,
    weight: UIFont.Weight,
    style: UIFont.TextStyle
  ) -> UIFont {
    let fontName = weight == .bold ? "Pretendard-Bold" : nil
    let font = fontName.flatMap { UIFont(name: $0, size: size) }
      ?? .systemFont(ofSize: size, weight: weight)
    return UIFontMetrics(forTextStyle: style).scaledFont(for: font)
  }
}
