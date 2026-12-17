import UIKit

final class SearchFiltersViewController: UIViewController {
  @IBOutlet private weak var radiusSlider: SearchRadiusSlider!
  @IBOutlet private weak var radiusScale: UIStackView!
  @IBOutlet private weak var radiusSelectionLabel: UILabel!
  @IBOutlet private var categoryButtons: [UIButton]!
  @IBOutlet private weak var locationStatusLabel: UILabel!
  @IBOutlet private weak var retryLocationButton: UIButton!
  @IBOutlet private weak var nextButton: UIButton!

  var draft = PlanningDraft()
  var automaticallyContinuesWhenLocated = false

  private let locationService = PlanningLocationService()
  private weak var permissionAlert: UIAlertController?
  private var isOpeningSettings = false
  private var isReturningHome = false
  private var isShowingRecommendations = false

  override func viewDidLoad() {
    super.viewDidLoad()

    self.navigationItem.title = "거리 및 카테고리 선택"
    self.navigationItem.backButtonDisplayMode = .minimal
    self.configureRadiusSlider()

    var configuration = UIButton.Configuration.filled()
    configuration.title = "다음"
    configuration.cornerStyle = .large
    configuration.contentInsets = .init(top: 14, leading: 16, bottom: 14, trailing: 16)
    self.nextButton.configuration = configuration
    self.nextButton.configurationUpdateHandler = { button in
      button.configuration?.baseBackgroundColor = button.isEnabled ? .systemOrange : .tertiaryLabel
      button.configuration?.baseForegroundColor = button.isEnabled ? .black : .secondaryLabel
    }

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
    if self.navigationController?.viewControllers.first === self,
       self.navigationController?.presentingViewController != nil {
      self.navigationItem.leftBarButtonItem = UIBarButtonItem(
        image: UIImage(systemName: "chevron.backward"),
        style: .plain,
        target: self,
        action: #selector(self.backButtonDidTap)
      )
      self.navigationItem.leftBarButtonItem?.accessibilityLabel = "뒤로"
    }
    self.isShowingRecommendations = false
    self.updateSelection()
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    self.locationService.activate()
  }

  override func viewDidDisappear(_ animated: Bool) {
    super.viewDidDisappear(animated)
    self.locationService.deactivate()
  }

  private func configureRadiusSlider() {
    let radii = PlanningDraft.availableRadiiMeters
    self.radiusSlider.maximumValue = Float(radii.count - 1)
    self.radiusSlider.accessibilityLabel = "탐색 거리"
    for radius in radii {
      let label = UILabel()
      label.text = "\(radius / 1_000)km"
      label.font = .preferredFont(forTextStyle: .caption2)
      label.adjustsFontForContentSizeCategory = true
      label.textColor = .secondaryLabel
      label.isAccessibilityElement = false
      self.radiusScale.addArrangedSubview(label)
    }
  }

  private func updateRadiusSelection() {
    let radii = PlanningDraft.availableRadiiMeters
    let index = radii.firstIndex { $0 == self.draft.radiusMeters }
    let value = Float(index ?? 0)
    if !self.radiusSlider.isTracking, self.radiusSlider.value != value {
      self.radiusSlider.setValue(value, animated: false)
    }
    if let index {
      let kilometers = radii[index] / 1_000
      self.radiusSelectionLabel.text = "선택한 거리: \(kilometers)km"
      self.radiusSlider.accessibilityValue = "\(kilometers)킬로미터"
    } else {
      self.radiusSelectionLabel.text = "선택한 거리 없음"
      self.radiusSlider.accessibilityValue = "미선택"
    }
  }

  private func updateSelection() {
    self.updateRadiusSelection()
    for button in self.categoryButtons {
      let category = PlaceCategory.allCases[button.tag]
      self.updateChip(
        button,
        title: category.displayName,
        isSelected: self.draft.selectedCategories.contains(category)
      )
    }
    self.updateNextButton()
  }

  private func updateNextButton() {
    self.nextButton.isEnabled = self.draft.origin != nil
      && self.draft.radiusMeters != nil
      && !self.draft.selectedCategories.isEmpty
  }

  private func updateChip(_ button: UIButton, title: String, isSelected: Bool) {
    var configuration = UIButton.Configuration.tinted()
    configuration.title = title
    configuration.titleLineBreakMode = .byWordWrapping
    configuration.cornerStyle = .medium
    configuration.contentInsets = .init(top: 8, leading: 8, bottom: 8, trailing: 8)
    configuration.baseForegroundColor = isSelected ? .black : .label
    configuration.background.backgroundColor =
      isSelected ? .systemOrange : .secondarySystemBackground
    configuration.image = isSelected ? UIImage(systemName: "checkmark") : nil
    configuration.imagePadding = 4
    button.configuration = configuration
    if isSelected {
      button.accessibilityTraits.insert(.selected)
    } else {
      button.accessibilityTraits.remove(.selected)
    }
  }

  private func updateLocation(_ state: PlanningLocationService.State) {
    self.locationStatusLabel.isHidden = true
    self.retryLocationButton.isHidden = true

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
    if self.automaticallyContinuesWhenLocated, self.nextButton.isEnabled {
      self.showRecommendations()
    }
  }

  private var canPresentLocationAlert: Bool {
    self.presentedViewController == nil
      && self.view.window != nil
      && !self.isOpeningSettings
      && !self.isReturningHome
      && !self.isMovingFromParent
      && !self.isShowingRecommendations
  }

  private func showPermissionAlert() {
    guard self.permissionAlert == nil, self.canPresentLocationAlert else { return }

    let alert = UIAlertController(
      title: "위치 권한이 필요해요",
      message: """
        주변 장소를 추천하려면 위치 권한이 필요해요.

        ‘설정으로 이동’을 눌러 위치를 ‘앱을 사용하는 동안’으로 바꿔 주세요.
        기기의 위치 서비스가 꺼져 있다면 설정 > 개인정보 보호 및 보안 > 위치 서비스에서 켜 주세요.
        """,
      preferredStyle: .alert
    )
    alert.addAction(UIAlertAction(title: "닫기", style: .cancel) { [weak self] _ in
      self?.backButtonDidTap()
    })
    alert.addAction(UIAlertAction(title: "설정으로 이동", style: .default) { [weak self] _ in
      self?.openLocationSettings()
    })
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
    self.isOpeningSettings = true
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

  @objc private func backButtonDidTap() {
    self.isReturningHome = true
    if self.navigationController?.viewControllers.first === self {
      self.navigationController?.dismiss(animated: true)
    } else {
      self.navigationController?.popViewController(animated: true)
    }
  }

  @IBAction private func radiusSliderDidChange(_ sender: SearchRadiusSlider) {
    let step = Int(sender.value.rounded())
    self.draft.setRadius(PlanningDraft.availableRadiiMeters[step])
    self.updateRadiusSelection()
    self.updateNextButton()
  }

  @IBAction private func radiusSliderDidFinish(_ sender: SearchRadiusSlider) {
    sender.setValue(sender.value.rounded(), animated: true)
    self.radiusSliderDidChange(sender)
  }

  @IBAction private func categoryButtonDidTap(_ sender: UIButton) {
    let category = PlaceCategory.allCases[sender.tag]
    var categories = self.draft.selectedCategories
    if let index = categories.firstIndex(of: category) {
      categories.remove(at: index)
    } else {
      categories.append(category)
    }
    self.draft.setCategories(categories)
    self.updateSelection()
  }

  @IBAction private func retryLocationButtonDidTap(_ sender: UIButton) {
    self.locationService.refresh()
  }

  @IBAction private func nextButtonDidTap(_ sender: UIButton) {
    self.showRecommendations()
  }

  private func showRecommendations() {
    guard self.nextButton.isEnabled,
          !self.isShowingRecommendations,
          !self.isReturningHome,
          !self.isMovingFromParent,
          let navigationController = self.navigationController,
          navigationController.topViewController === self
    else { return }

    let storyboard = UIStoryboard(name: "Recommendations", bundle: nil)
    guard let recommendations = storyboard.instantiateInitialViewController()
      as? RecommendationsViewController
    else { return }

    self.isShowingRecommendations = true
    self.automaticallyContinuesWhenLocated = false
    recommendations.draft = self.draft
    recommendations.onDraftChange = { [weak self] draft in
      self?.draft = draft
    }
    recommendations.hidesBottomBarWhenPushed = true
    navigationController.pushViewController(recommendations, animated: true)
  }
}

/// VoiceOver에서 한 번 조절할 때 거리 선택지 한 단계만 이동한다.
final class SearchRadiusSlider: UISlider {
  override func accessibilityIncrement() {
    self.setValue(self.value.rounded() + 1, animated: true)
    self.sendActions(for: .valueChanged)
  }

  override func accessibilityDecrement() {
    self.setValue(self.value.rounded() - 1, animated: true)
    self.sendActions(for: .valueChanged)
  }
}
