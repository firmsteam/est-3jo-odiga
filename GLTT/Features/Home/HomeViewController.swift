import CoreLocation
import Darwin
import MapKit
import UIKit

final class HomeViewController: UIViewController {
  private enum LocationPermissionSource {
    case launch
    case randomRecommendation
  }

  static let recommendationTabTitle = String(localized: "장소 추천")

  @IBOutlet private weak var themeButton: UIButton!
  @IBOutlet private weak var titleLabel: UILabel!
  @IBOutlet private weak var subtitleLabel: UILabel!
  @IBOutlet private weak var accentLabel: UILabel!
  @IBOutlet private weak var mascotImageView: UIImageView!
  @IBOutlet private weak var startButton: UIButton!
  @IBOutlet private weak var randomButton: UIButton!

  private let themeStore = ThemeStore()
  private let brandColor = UIColor(named: "brandPrimary") ?? .systemOrange
  private let mascotSpeechBubble = MascotSpeechBubbleView()
  private let mascotSpeechLabel = UILabel()
  private let mascotSpeechDot = UIView()
  private var mascotSpeechDismissal: Task<Void, Never>?
  private var locationPermissionSourceAwaitingSettings: LocationPermissionSource?
  private var locationService: PlanningLocationService?
  private var launchLocationService: PlanningLocationService?
  private var launchGeocodingRequest: MKReverseGeocodingRequest?
  private var didFinishLaunchRegionCheck = false
  private var isLaunchLocationDenied = false
  private var didShowLaunchLocationPermissionAlert = false
  private var isOutsideJeju = false
  private var didShowOutsideJejuAlert = false

  private var isCheckingLaunchRegion: Bool {
    self.launchLocationService != nil || self.launchGeocodingRequest != nil
  }

  private static let mascotSpeechMessages = [
    "오널은 어디 가코?",
    "제주 바당 보레 가게.",
    "오름에 강 바람 쐬게.",
    "돌담질 따라 천천이 걸어 보게.",
    "귤 먹엉 상큼하게 하루 시작허게!",
    "무신 걸 먹으코?",
    "놀멍 쉬멍 가게!",
    "바당 바람이 산도롱하다!",
    "제주도 오난 어떵허우꽈?",
    "제주에 혼저 옵서!",
  ]
  private static let mascotSpeechFadeDuration: TimeInterval = 0.25

  override func viewDidLoad() {
    super.viewDidLoad()

    self.applyIntroTypography()
    self.configureMascotInteraction()
    self.registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) {
      (home: HomeViewController, _: UITraitCollection) in
      home.applyIntroTypography()
    }

    var themeConfiguration = UIButton.Configuration.glass()
    themeConfiguration.image = UIImage(named: "HomeTheme")?.withRenderingMode(.alwaysTemplate)
    themeConfiguration.baseForegroundColor = UIColor(named: "iconPrimary")
    themeConfiguration.cornerStyle = .capsule
    themeConfiguration.contentInsets = .zero
    self.themeButton.configuration = themeConfiguration
    self.themeButton.accessibilityLabel = "테마 선택"
    self.themeButton.showsMenuAsPrimaryAction = true
    self.updateThemeMenu()

    var randomConfiguration = UIButton.Configuration.prominentGlass()
    randomConfiguration.baseBackgroundColor = self.brandColor
    self.randomButton.configuration = self.planningButtonConfiguration(
      randomConfiguration,
      title: nil
    )
    self.configureRandomButtonTitle()

    var startConfiguration = UIButton.Configuration.glass()
    startConfiguration.baseForegroundColor = UIColor(named: "textPrimary")
    self.startButton.configuration = self.planningButtonConfiguration(
      startConfiguration,
      title: "원하는 거리와 카테고리를 고를래요"
    )

    NotificationCenter.default.addObserver(
      self,
      selector: #selector(self.sceneDidActivate(_:)),
      name: UIScene.didActivateNotification,
      object: nil
    )
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(self.sceneDidEnterBackground(_:)),
      name: UIScene.didEnterBackgroundNotification,
      object: nil
    )
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    self.navigationController?.setNavigationBarHidden(true, animated: animated)
    self.applyTabBarStyle()
    self.updateThemeMenu()
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    self.checkLaunchRegion()
    self.showLaunchAlertsIfNeeded()
  }

  override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    self.cancelLaunchRegionCheck()
    self.mascotSpeechDismissal?.cancel()
    self.mascotSpeechDismissal = nil
    self.mascotImageView.layer.removeAllAnimations()
    self.mascotImageView.transform = .identity
    self.mascotSpeechBubble.layer.removeAllAnimations()
    self.mascotSpeechBubble.alpha = 0
    self.mascotSpeechBubble.isHidden = true
    self.mascotSpeechDot.layer.removeAllAnimations()
    self.mascotSpeechDot.alpha = 0
    if self.locationService != nil {
      self.finishRandomLocationRequest()
    }
  }

  static func homeNavigationController(in tabs: UITabBarController) -> UINavigationController? {
    tabs.viewControllers?.compactMap { $0 as? UINavigationController }.first {
      $0.viewControllers.first is HomeViewController
    }
  }

  override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
    super.prepare(for: segue, sender: sender)

    if segue.identifier == "showRandomRecommendations",
       let recommendations = segue.destination as? RecommendationsViewController,
       let draft = sender as? PlanningDraft {
      recommendations.draft = draft
      recommendations.hidesBottomBarWhenPushed = true
    } else if segue.identifier == "showSearchFilters",
              let filters = segue.destination as? SearchFiltersViewController {
      filters.draft = sender as? PlanningDraft ?? PlanningDraft()
      filters.hidesBottomBarWhenPushed = true
    }
  }

  private func applyIntroTypography() {
    self.applyDisplayStyle(to: self.titleLabel, size: 40, lineHeight: 48, textStyle: .largeTitle)
    self.applyDisplayStyle(to: self.subtitleLabel, size: 24, lineHeight: 30, textStyle: .title2)
    self.applyDisplayStyle(to: self.accentLabel, size: 24, lineHeight: 30, textStyle: .title2)
  }

  private func applyDisplayStyle(
    to label: UILabel,
    size: CGFloat,
    lineHeight: CGFloat,
    textStyle: UIFont.TextStyle
  ) {
    guard let text = label.text else { return }

    let metrics = UIFontMetrics(forTextStyle: textStyle)
    let font = UIFont(name: "Jua-Regular", size: size) ?? .systemFont(ofSize: size)
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    paragraph.lineBreakMode = .byWordWrapping
    paragraph.minimumLineHeight = metrics.scaledValue(for: lineHeight)
    paragraph.maximumLineHeight = paragraph.minimumLineHeight
    label.attributedText = NSAttributedString(
      string: text,
      attributes: [.font: metrics.scaledFont(for: font), .paragraphStyle: paragraph]
    )
  }

  private static func buttonFont() -> UIFont {
    let font = UIFont(name: "AppleSDGothicNeo-Bold", size: 16)
      ?? .systemFont(ofSize: 16, weight: .bold)
    return UIFontMetrics(forTextStyle: .body).scaledFont(for: font)
  }

  private func configureMascotInteraction() {
    guard let contentView = self.mascotImageView.superview else { return }

    let button = UIButton(type: .custom)
    button.accessibilityLabel = "캐릭터"
    button.accessibilityHint = "말풍선을 보여줘요."
    button.addTarget(self, action: #selector(self.mascotButtonDidTap), for: .touchUpInside)
    button.translatesAutoresizingMaskIntoConstraints = false
    self.mascotImageView.isUserInteractionEnabled = true
    self.mascotImageView.addSubview(button)

    let bubble = self.mascotSpeechBubble
    bubble.backgroundColor = .clear
    bubble.isOpaque = false
    bubble.contentMode = .redraw
    bubble.layer.shadowColor = UIColor.black.cgColor
    bubble.layer.shadowOpacity = 0.14
    bubble.layer.shadowOffset = CGSize(width: 0, height: 4)
    bubble.layer.shadowRadius = 5
    bubble.alpha = 0
    bubble.isHidden = true
    bubble.isUserInteractionEnabled = false
    bubble.translatesAutoresizingMaskIntoConstraints = false
    contentView.addSubview(bubble)

    let dot = self.mascotSpeechDot
    let dotSize: CGFloat = 16
    dot.backgroundColor = MascotSpeechBubbleView.fillColor
    dot.layer.cornerRadius = dotSize / 2
    dot.layer.borderWidth = 1
    dot.layer.borderColor = MascotSpeechBubbleView.outlineColor.cgColor
    dot.alpha = 0
    dot.isUserInteractionEnabled = false
    dot.translatesAutoresizingMaskIntoConstraints = false
    contentView.addSubview(dot)

    let verticalPadding: CGFloat = 10
    let horizontalPadding: CGFloat = 18
    let label = self.mascotSpeechLabel
    label.font = .preferredFont(forTextStyle: .headline)
    label.adjustsFontForContentSizeCategory = true
    label.textColor = .black
    label.textAlignment = .center
    label.numberOfLines = 0
    label.lineBreakMode = .byWordWrapping
    label.setContentHuggingPriority(.required, for: .horizontal)
    label.translatesAutoresizingMaskIntoConstraints = false
    bubble.addSubview(label)

    NSLayoutConstraint.activate([
      button.topAnchor.constraint(equalTo: self.mascotImageView.topAnchor),
      button.leadingAnchor.constraint(equalTo: self.mascotImageView.leadingAnchor),
      button.trailingAnchor.constraint(equalTo: self.mascotImageView.trailingAnchor),
      button.bottomAnchor.constraint(equalTo: self.mascotImageView.bottomAnchor),
      bubble.centerXAnchor.constraint(equalTo: self.mascotImageView.centerXAnchor),
      bubble.bottomAnchor.constraint(
        equalTo: self.mascotImageView.topAnchor,
        constant: 4 + MascotSpeechBubbleView.tailHeight
      ),
      bubble.leadingAnchor.constraint(
        greaterThanOrEqualTo: contentView.leadingAnchor,
        constant: 24
      ),
      bubble.trailingAnchor.constraint(
        lessThanOrEqualTo: contentView.trailingAnchor,
        constant: -24
      ),
      dot.centerXAnchor.constraint(equalTo: bubble.centerXAnchor),
      dot.centerYAnchor.constraint(equalTo: bubble.centerYAnchor),
      dot.widthAnchor.constraint(equalToConstant: dotSize),
      dot.heightAnchor.constraint(equalTo: dot.widthAnchor),
      label.topAnchor.constraint(equalTo: bubble.topAnchor, constant: verticalPadding),
      label.leadingAnchor.constraint(equalTo: bubble.leadingAnchor, constant: horizontalPadding),
      label.trailingAnchor.constraint(equalTo: bubble.trailingAnchor, constant: -horizontalPadding),
      label.bottomAnchor.constraint(
        equalTo: bubble.bottomAnchor,
        constant: -(verticalPadding + MascotSpeechBubbleView.tailHeight)
      ),
    ])
  }

  @objc private func mascotButtonDidTap() {
    guard self.mascotSpeechBubble.isHidden else { return }

    let previousMessage = self.mascotSpeechLabel.text
    let messages = Self.mascotSpeechMessages.filter { $0 != previousMessage }
    guard let message = messages.randomElement() else { return }

    self.mascotSpeechLabel.text = message
    self.animateMascotBounce()
    self.animateMascotSpeechVisibility(isVisible: true)
    UIAccessibility.post(notification: .announcement, argument: message)
    self.mascotSpeechDismissal = Task { [weak self] in
      try? await Task.sleep(for: .seconds(3))
      guard !Task.isCancelled else { return }
      self?.mascotSpeechDismissal = nil
      self?.animateMascotSpeechVisibility(isVisible: false)
    }
  }

  private func animateMascotBounce() {
    guard !UIAccessibility.isReduceMotionEnabled else { return }
    let mascot: UIImageView = self.mascotImageView

    UIView.animateKeyframes(
      withDuration: 0.45,
      delay: 0,
      options: [.calculationModeCubic]
    ) {
      UIView.addKeyframe(withRelativeStartTime: 0, relativeDuration: 0.35) {
        mascot.transform = CGAffineTransform(translationX: 0, y: -8)
      }
      UIView.addKeyframe(withRelativeStartTime: 0.35, relativeDuration: 0.4) {
        mascot.transform = CGAffineTransform(scaleX: 1.025, y: 0.975)
      }
      UIView.addKeyframe(withRelativeStartTime: 0.75, relativeDuration: 0.25) {
        mascot.transform = .identity
      }
    }
  }

  private func animateMascotSpeechVisibility(isVisible: Bool) {
    let bubble = self.mascotSpeechBubble
    let dot = self.mascotSpeechDot
    if isVisible {
      if bubble.isHidden && !UIAccessibility.isReduceMotionEnabled {
        bubble.transform = CGAffineTransform(scaleX: 0.25, y: 0.25)
        dot.alpha = 1
      }
      bubble.isHidden = false
    }

    UIView.animate(
      withDuration: Self.mascotSpeechFadeDuration,
      delay: 0,
      options: [.beginFromCurrentState, .curveEaseInOut],
      animations: {
        bubble.alpha = isVisible ? 1 : 0
        bubble.transform = .identity
        dot.alpha = 0
      },
      completion: { finished in
        if finished && !isVisible && bubble.alpha == 0 {
          bubble.isHidden = true
        }
      }
    )
  }

  private func configureRandomButtonTitle() {
    let label = UILabel()
    label.text = "어디든 다 좋아요"
    label.font = Self.buttonFont()
    label.adjustsFontForContentSizeCategory = true
    label.textColor = UIColor(named: "textOnBrand")
    label.numberOfLines = 0
    label.textAlignment = .center
    label.isAccessibilityElement = false
    label.translatesAutoresizingMaskIntoConstraints = false
    self.randomButton.accessibilityLabel = label.text
    self.randomButton.addSubview(label)
    NSLayoutConstraint.activate([
      label.leadingAnchor.constraint(equalTo: self.randomButton.leadingAnchor, constant: 16),
      label.trailingAnchor.constraint(equalTo: self.randomButton.trailingAnchor, constant: -16),
      label.centerYAnchor.constraint(equalTo: self.randomButton.centerYAnchor),
      label.topAnchor.constraint(greaterThanOrEqualTo: self.randomButton.topAnchor, constant: 12),
    ])
  }

  private func planningButtonConfiguration(
    _ base: UIButton.Configuration,
    title: String?
  ) -> UIButton.Configuration {
    var configuration = base
    configuration.title = title
    configuration.buttonSize = .large
    configuration.cornerStyle = .capsule
    configuration.contentInsets = .init(top: 12, leading: 16, bottom: 12, trailing: 16)
    configuration.titleLineBreakMode = .byWordWrapping
    configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer {
      attributes in
      var attributes = attributes
      attributes.font = Self.buttonFont()
      return attributes
    }
    return configuration
  }

  private func applyTabBarStyle() {
    guard let controller = self.tabBarController else { return }

    controller.tabBar.tintColor = self.brandColor
    controller.tabBar.unselectedItemTintColor = UIColor(named: "textPrimary")
    if let home = Self.homeNavigationController(in: controller) {
      let icon = UIImage.homeRouteTab.withRenderingMode(.alwaysTemplate)
      home.tabBarItem.title = Self.recommendationTabTitle
      home.tabBarItem.image = icon
      home.tabBarItem.selectedImage = icon
    }
    if let recentRoutes = controller.viewControllers?.first(where: { child in
      let root = (child as? UINavigationController)?.viewControllers.first ?? child
      return root is RecentRoutesViewController
    }) {
      recentRoutes.tabBarItem.title = "최근 경로"
      recentRoutes.tabBarItem.image = UIImage(named: "HomeRecentTab")
    }

    let appearance = controller.tabBar.standardAppearance
    appearance.selectionIndicatorTintColor = UIColor(named: "backgroundSubtle")
    let font = UIFont(name: "AppleSDGothicNeo-Bold", size: 12)
      ?? .systemFont(ofSize: 12, weight: .bold)
    for item in [
      appearance.stackedLayoutAppearance,
      appearance.inlineLayoutAppearance,
      appearance.compactInlineLayoutAppearance,
    ] {
      item.normal.titleTextAttributes[.font] = font
      item.selected.titleTextAttributes[.font] = font
    }
    controller.tabBar.standardAppearance = appearance
    controller.tabBar.scrollEdgeAppearance = appearance
  }

  private func updateThemeMenu() {
    let currentTheme = self.themeStore.theme
    let actions = AppTheme.allCases.map { theme in
      UIAction(title: self.title(for: theme), state: currentTheme == theme ? .on : .off) {
        [weak self] _ in
        guard let self else { return }
        self.themeStore.theme = theme
        self.view.window?.overrideUserInterfaceStyle = theme.interfaceStyle
        self.updateThemeMenu()
      }
    }
    self.themeButton.accessibilityValue = self.title(for: currentTheme)
    self.themeButton.menu = UIMenu(options: .singleSelection, children: actions)
  }

  private func title(for theme: AppTheme) -> String {
    switch theme {
    case .system: "시스템"
    case .light: "라이트"
    case .dark: "다크"
    }
  }

  private func checkLaunchRegion() {
    guard self.viewIfLoaded?.window?.windowScene?.activationState == .foregroundActive,
          self.navigationController?.topViewController === self,
          !self.didFinishLaunchRegionCheck,
          !self.isCheckingLaunchRegion,
          self.locationService == nil
    else { return }

    let service = PlanningLocationService()
    service.onStateChange = { [weak self] state in
      self?.handleLaunchLocation(state)
    }
    self.launchLocationService = service
    service.activate()
  }

  private func handleLaunchLocation(_ state: PlanningLocationService.State) {
    switch state {
    case .awaitingAuthorization, .locating:
      return
    case .denied:
      self.isLaunchLocationDenied = true
      self.finishLaunchRegionCheck()
      self.showLaunchAlertsIfNeeded()
    case .failed:
      self.finishLaunchRegionCheck()
    case .available(let coordinate):
      self.launchLocationService?.deactivate()
      self.launchLocationService = nil
      self.lookupLaunchRegion(at: coordinate)
    }
  }

  private func lookupLaunchRegion(at coordinate: Coordinate) {
    // 제주권 주변 섬을 포함한 넓은 범위 안에서만 행정구역 조회가 필요하다.
    guard (32.5...34.5).contains(coordinate.latitude),
          (125...128).contains(coordinate.longitude)
    else {
      self.applyLaunchRegion(isOutside: true)
      return
    }

    let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
    guard let request = MKReverseGeocodingRequest(location: location) else {
      self.finishLaunchRegionCheck()
      return
    }
    request.preferredLocale = Locale(identifier: "ko_KR")
    self.launchGeocodingRequest = request

    Task { [weak self] in
      let address = try? await request.mapItems.first?.addressRepresentations
      guard let self, self.launchGeocodingRequest === request else { return }
      self.launchGeocodingRequest = nil

      guard let address,
            let isOutside = Self.isOutsideJeju(
              countryCode: address.region?.identifier,
              city: address.cityName,
              fullAddress: address.fullAddress(includingRegion: false, singleLine: true)
            )
      else {
        self.finishLaunchRegionCheck()
        return
      }
      self.applyLaunchRegion(isOutside: isOutside)
    }
  }

  private static func isOutsideJeju(
    countryCode: String?,
    city: String?,
    fullAddress: String?
  ) -> Bool? {
    if let countryCode, countryCode != "KR" { return true }

    let addressParts = (fullAddress ?? "").split(whereSeparator: { $0.isWhitespace })
    let administrativeArea = addressParts.first { $0 != "대한민국" && $0 != "한국" }
    let jejuNames: Set<String> = ["제주특별자치도", "제주도", "제주", "제주시", "서귀포", "서귀포시"]
    if let administrativeArea, jejuNames.contains(String(administrativeArea)) { return false }
    if let city, !city.isEmpty { return !jejuNames.contains(city) }
    return nil
  }

  private func cancelLaunchRegionCheck() {
    self.launchLocationService?.deactivate()
    self.launchLocationService = nil
    self.launchGeocodingRequest?.cancel()
    self.launchGeocodingRequest = nil
  }

  private func finishLaunchRegionCheck() {
    self.didFinishLaunchRegionCheck = true
    self.cancelLaunchRegionCheck()
  }

  private func applyLaunchRegion(isOutside: Bool) {
    self.isOutsideJeju = isOutside
    if !isOutside {
      self.didShowOutsideJejuAlert = false
    }
    self.finishLaunchRegionCheck()
    self.showOutsideJejuAlertIfNeeded()
  }

  private func showLaunchAlertsIfNeeded() {
    if self.isLaunchLocationDenied,
       !self.didShowLaunchLocationPermissionAlert,
       self.viewIfLoaded?.window?.windowScene?.activationState == .foregroundActive,
       self.navigationController?.topViewController === self {
      self.showLocationPermissionAlert(for: .launch)
      return
    }

    self.showOutsideJejuAlertIfNeeded()
  }

  private func showOutsideJejuAlertIfNeeded() {
    guard self.isOutsideJeju,
          !self.didShowOutsideJejuAlert,
          self.viewIfLoaded?.window?.windowScene?.activationState == .foregroundActive,
          self.navigationController?.topViewController === self,
          self.presentedViewController == nil,
          let alert = self.storyboard?.instantiateViewController(
            withIdentifier: "HomeRegionAlert"
          )
    else { return }

    self.didShowOutsideJejuAlert = true
    self.present(alert, animated: true)
  }

  @IBAction private func randomButtonDidTap(_ sender: UIButton) {
    self.requestRandomLocation()
  }

  private func requestRandomLocation() {
    guard self.locationService == nil,
          self.view.window != nil,
          self.navigationController?.topViewController === self
    else { return }

    self.cancelLaunchRegionCheck()
    self.randomButton.isEnabled = false
    self.randomButton.configuration?.showsActivityIndicator = true
    let service = PlanningLocationService()
    service.onStateChange = { [weak self] state in
      self?.updateRandomLocation(state)
    }
    self.locationService = service
    service.activate()
  }

  private func updateRandomLocation(_ state: PlanningLocationService.State) {
    switch state {
    case .awaitingAuthorization:
      self.randomButton.accessibilityValue = "위치 권한을 확인하는 중이에요."
    case .locating:
      self.randomButton.accessibilityValue = "현재 위치를 확인하는 중이에요."
    case .available(let coordinate):
      self.finishRandomLocationRequest()
      var draft = self.makeRandomDraft()
      draft.origin = coordinate
      self.performSegue(withIdentifier: "showRandomRecommendations", sender: draft)
    case .denied:
      self.finishRandomLocationRequest()
      self.showLocationPermissionAlert(for: .randomRecommendation)
    case .failed:
      self.finishRandomLocationRequest()
      self.showRandomLocationRetryAlert()
    }
  }

  private func finishRandomLocationRequest() {
    self.locationService?.deactivate()
    self.locationService = nil
    self.randomButton.isEnabled = true
    self.randomButton.configuration?.showsActivityIndicator = false
    self.randomButton.accessibilityValue = nil
  }

  private func showLocationPermissionAlert(for source: LocationPermissionSource) {
    guard self.presentedViewController == nil,
          let alert = SearchLocationPermissionAlert.make()
    else { return }

    if source == .launch {
      self.didShowLaunchLocationPermissionAlert = true
    }
    alert.onSettings = { [weak self, weak alert] in
      guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
      alert?.dismiss(animated: true) {
        self?.locationPermissionSourceAwaitingSettings = source
        UIApplication.shared.open(url) { didOpen in
          if !didOpen {
            self?.locationPermissionSourceAwaitingSettings = nil
          }
        }
      }
    }
    self.present(alert, animated: true)
  }

  private func showRandomLocationRetryAlert() {
    guard self.presentedViewController == nil else { return }
    let alert = UIAlertController(
      title: "위치를 다시 확인해 주세요",
      message: "아직 현재 위치를 받지 못했어요. 잠시 후 다시 시도해 주세요.",
      preferredStyle: .alert
    )
    alert.addAction(UIAlertAction(title: "닫기", style: .cancel))
    alert.addAction(UIAlertAction(title: "다시 시도", style: .default) { [weak self] _ in
      self?.requestRandomLocation()
    })
    self.present(alert, animated: true)
  }

  @objc private func sceneDidActivate(_ notification: Notification) {
    guard let scene = notification.object as? UIScene,
          scene === self.viewIfLoaded?.window?.windowScene
    else { return }

    let source = self.locationPermissionSourceAwaitingSettings
    self.locationPermissionSourceAwaitingSettings = nil
    if source == .randomRecommendation {
      self.requestRandomLocation()
      return
    }

    if source == .launch {
      self.didFinishLaunchRegionCheck = false
      self.isLaunchLocationDenied = false
    }
    self.checkLaunchRegion()
    self.showLaunchAlertsIfNeeded()
  }

  @objc private func sceneDidEnterBackground(_ notification: Notification) {
    guard let scene = notification.object as? UIScene,
          scene === self.viewIfLoaded?.window?.windowScene
    else { return }

    self.cancelLaunchRegionCheck()
    self.didFinishLaunchRegionCheck = false
    self.isLaunchLocationDenied = false
  }

  private func makeRandomDraft() -> PlanningDraft {
    var draft = PlanningDraft()
    guard let radius = PlanningDraft.availableRadiiMeters.randomElement() else { return draft }

    let categories = PlaceCategory.allCases.shuffled()
    let count = Int.random(in: 1...categories.count)
    draft.setRadius(radius)
    draft.setCategories(Array(categories.prefix(count)))
    return draft
  }

  func openSearchFilters(draft: PlanningDraft) {
    guard self.navigationController?.topViewController === self else { return }
    self.performSegue(withIdentifier: "showSearchFilters", sender: draft)
  }
}

final class HomeRegionAlertViewController: UIViewController {
  @IBOutlet private weak var panel: UIView!
  @IBOutlet private weak var heading: UILabel!
  @IBOutlet private weak var confirmButton: UIButton!

  override func viewDidLoad() {
    super.viewDidLoad()
    self.view.backgroundColor = UIColor(named: "overlayDim")
    self.view.accessibilityViewIsModal = true

    let glass = UIVisualEffectView(effect: UIGlassEffect(style: .regular))
    let surfaceColor = UIColor(named: "backgroundSurface")
    glass.contentView.backgroundColor = surfaceColor?.withAlphaComponent(0.60)
    glass.layer.cornerRadius = 38
    glass.layer.cornerCurve = .continuous
    glass.clipsToBounds = true
    self.panel.layer.shadowColor = UIColor.black.cgColor
    self.panel.layer.shadowOpacity = 0.23
    self.panel.layer.shadowRadius = 20
    self.panel.layer.shadowOffset = CGSize(width: 0, height: 10)
    glass.translatesAutoresizingMaskIntoConstraints = false
    self.panel.insertSubview(glass, at: 0)
    NSLayoutConstraint.activate([
      glass.topAnchor.constraint(equalTo: self.panel.topAnchor),
      glass.bottomAnchor.constraint(equalTo: self.panel.bottomAnchor),
      glass.leadingAnchor.constraint(equalTo: self.panel.leadingAnchor),
      glass.trailingAnchor.constraint(equalTo: self.panel.trailingAnchor),
    ])

    let font = UIFont(name: "AppleSDGothicNeo-Bold", size: 17)
      ?? .systemFont(ofSize: 17, weight: .bold)
    self.heading.font = UIFontMetrics(forTextStyle: .headline).scaledFont(for: font)
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    paragraph.lineSpacing = 4
    self.heading.attributedText = NSAttributedString(
      string: self.heading.text ?? "",
      attributes: [.paragraphStyle: paragraph]
    )
    self.heading.accessibilityTraits.insert(.header)

    var configuration = UIButton.Configuration.filled()
    configuration.title = self.confirmButton.title(for: .normal)
    configuration.cornerStyle = .capsule
    configuration.baseBackgroundColor = UIColor(named: "brandPrimary")
    configuration.baseForegroundColor = UIColor(named: "textOnBrand")
    configuration.contentInsets = .init(top: 10, leading: 8, bottom: 10, trailing: 8)
    configuration.titleTextAttributesTransformer = .init { attributes in
      var updated = attributes
      let font = UIFont(name: "AppleSDGothicNeo-ExtraBold", size: 15)
        ?? .systemFont(ofSize: 15, weight: .heavy)
      updated.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(for: font)
      return updated
    }
    self.confirmButton.configuration = configuration
  }

  @IBAction private func confirmButtonDidTap(_ sender: UIButton) {
    exit(EXIT_SUCCESS)
  }
}

private final class MascotSpeechBubbleView: UIView {
  static let tailHeight: CGFloat = 11
  static let fillColor = UIColor(white: 1, alpha: 0.88)
  static let outlineColor = UIColor(white: 0.78, alpha: 1)
  private static let outlineWidth: CGFloat = 1

  override func layoutSubviews() {
    super.layoutSubviews()

    CATransaction.begin()
    CATransaction.setDisableActions(true)
    self.layer.shadowPath = self.makeOutline().cgPath
    CATransaction.commit()
  }

  override func draw(_ rect: CGRect) {
    let outline = self.makeOutline()
    Self.fillColor.setFill()
    outline.fill()
    Self.outlineColor.setStroke()
    outline.lineWidth = Self.outlineWidth
    outline.lineJoinStyle = .round
    outline.stroke()
  }

  private func makeOutline() -> UIBezierPath {
    let inset = Self.outlineWidth / 2
    let area = self.bounds.insetBy(dx: inset, dy: inset)
    let top = area.minY
    let bottom = area.maxY - Self.tailHeight
    let left = area.minX
    let right = area.maxX
    let center = area.midX
    let tailHalfWidth: CGFloat = 7.5
    let radius = min(20, (bottom - top) / 2, area.width / 2 - tailHalfWidth)

    let outline = UIBezierPath()
    outline.move(to: CGPoint(x: left + radius, y: top))
    outline.addLine(to: CGPoint(x: right - radius, y: top))
    outline.addQuadCurve(
      to: CGPoint(x: right, y: top + radius),
      controlPoint: CGPoint(x: right, y: top)
    )
    outline.addLine(to: CGPoint(x: right, y: bottom - radius))
    outline.addQuadCurve(
      to: CGPoint(x: right - radius, y: bottom),
      controlPoint: CGPoint(x: right, y: bottom)
    )
    outline.addLine(to: CGPoint(x: center + tailHalfWidth, y: bottom))
    outline.addLine(to: CGPoint(x: center, y: area.maxY))
    outline.addLine(to: CGPoint(x: center - tailHalfWidth, y: bottom))
    outline.addLine(to: CGPoint(x: left + radius, y: bottom))
    outline.addQuadCurve(
      to: CGPoint(x: left, y: bottom - radius),
      controlPoint: CGPoint(x: left, y: bottom)
    )
    outline.addLine(to: CGPoint(x: left, y: top + radius))
    outline.addQuadCurve(
      to: CGPoint(x: left + radius, y: top),
      controlPoint: CGPoint(x: left, y: top)
    )
    outline.close()

    return outline
  }
}
