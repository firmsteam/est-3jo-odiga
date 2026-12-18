import UIKit

final class HomeViewController: UIViewController {
  @IBOutlet private weak var themeButton: UIButton!
  @IBOutlet private weak var introStack: UIStackView!
  @IBOutlet private weak var titleLabel: UILabel!
  @IBOutlet private weak var subtitleLabel: UILabel!
  @IBOutlet private weak var tagline: UIStackView!
  @IBOutlet private weak var accentLabel: UILabel!
  @IBOutlet private weak var startButton: UIButton!
  @IBOutlet private weak var randomButton: UIButton!

  private let themeStore = ThemeStore()
  private let brandColor = UIColor(named: "brandPrimary") ?? .systemOrange
  private var isWaitingForLocationSettings = false
  private var locationService: PlanningLocationService?

  private lazy var taglineWidth: NSLayoutConstraint = {
    let constraint = self.tagline.widthAnchor.constraint(equalToConstant: 300)
    constraint.priority = UILayoutPriority(999)
    constraint.isActive = true
    return constraint
  }()

  override func viewDidLoad() {
    super.viewDidLoad()

    self.titleLabel.font = self.displayFont(size: 40, textStyle: .largeTitle)
    self.applyTaglineAppearance()
    self.registerForTraitChanges([
      UITraitUserInterfaceStyle.self, UITraitPreferredContentSizeCategory.self,
    ]) {
      (home: HomeViewController, _: UITraitCollection) in
      home.applyTaglineAppearance()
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
      title: "직접 거리/카테고리 선택 할게요"
    )

    NotificationCenter.default.addObserver(
      self,
      selector: #selector(self.sceneDidActivate(_:)),
      name: UIScene.didActivateNotification,
      object: nil
    )
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    self.navigationController?.setNavigationBarHidden(true, animated: animated)
    self.applyTaglineAppearance()
    self.applyTabBarStyle()
    self.updateThemeMenu()
  }

  override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    if self.locationService != nil {
      self.finishRandomLocationRequest()
    }
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()

    let width = min(self.taglineWidth.constant, self.introStack.bounds.width)
    guard width > 0, self.subtitleLabel.preferredMaxLayoutWidth != width else { return }
    self.subtitleLabel.preferredMaxLayoutWidth = width
    self.accentLabel.preferredMaxLayoutWidth = width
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

  private func displayFont(size: CGFloat, textStyle: UIFont.TextStyle) -> UIFont {
    let font = UIFont(name: "Jua-Regular", size: size) ?? .systemFont(ofSize: size, weight: .bold)
    return UIFontMetrics(forTextStyle: textStyle).scaledFont(for: font)
  }

  private func applyTaglineAppearance() {
    let isDark = self.traitCollection.userInterfaceStyle == .dark
    let width: CGFloat = isDark ? 251 : 300
    self.introStack.spacing = isDark ? 6 : 8
    self.taglineWidth.constant = width
    self.subtitleLabel.preferredMaxLayoutWidth = width
    self.accentLabel.preferredMaxLayoutWidth = width

    let metrics = UIFontMetrics(forTextStyle: .body)
    let noto = UIFont(name: "NotoSansKR-Medium", size: 20)
      ?? .systemFont(ofSize: 20, weight: .medium)
    let font = metrics.scaledFont(for: noto)
    let labels: [(UILabel, CGFloat)] = [(self.subtitleLabel, 22), (self.accentLabel, 26)]
    for (label, lineHeight) in labels {
      label.font = font
      guard let text = label.text else { continue }
      let paragraph = NSMutableParagraphStyle()
      paragraph.alignment = .center
      paragraph.lineBreakMode = .byCharWrapping
      paragraph.minimumLineHeight = metrics.scaledValue(for: lineHeight)
      paragraph.maximumLineHeight = paragraph.minimumLineHeight
      label.attributedText = NSAttributedString(
        string: text,
        attributes: [.paragraphStyle: paragraph]
      )
    }
  }

  private static func buttonFont() -> UIFont {
    let font = UIFont(name: "AppleSDGothicNeo-Bold", size: 16)
      ?? .systemFont(ofSize: 16, weight: .bold)
    return UIFontMetrics(forTextStyle: .body).scaledFont(for: font)
  }

  private func configureRandomButtonTitle() {
    let label = UILabel()
    label.text = "다 랜덤으로 할래요!"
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

  @IBAction private func randomButtonDidTap(_ sender: UIButton) {
    self.requestRandomLocation()
  }

  private func requestRandomLocation() {
    guard self.locationService == nil,
          self.view.window != nil,
          self.navigationController?.topViewController === self
    else { return }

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
      self.showRandomLocationPermissionAlert()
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

  private func showRandomLocationPermissionAlert() {
    guard self.presentedViewController == nil,
          let alert = SearchLocationPermissionAlert.make()
    else { return }

    alert.onSettings = { [weak self, weak alert] in
      guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
      alert?.dismiss(animated: true) {
        self?.isWaitingForLocationSettings = true
        UIApplication.shared.open(url) { didOpen in
          if !didOpen {
            self?.isWaitingForLocationSettings = false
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
    guard self.isWaitingForLocationSettings,
          let scene = notification.object as? UIScene,
          scene === self.viewIfLoaded?.window?.windowScene
    else { return }
    self.isWaitingForLocationSettings = false
    self.requestRandomLocation()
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
