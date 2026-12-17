import UIKit

final class HomeViewController: UIViewController {
  @IBOutlet private weak var themeButton: UIButton!
  @IBOutlet private weak var titleLabel: UILabel!
  @IBOutlet private weak var subtitleLabel: UILabel!
  @IBOutlet private weak var accentLabel: UILabel!
  @IBOutlet private weak var startButton: UIButton!
  @IBOutlet private weak var randomButton: UIButton!

  private let themeStore = ThemeStore()
  private let brandColor = UIColor(named: "HomeBrand") ?? .systemOrange

  override func viewDidLoad() {
    super.viewDidLoad()

    self.navigationItem.backButtonDisplayMode = .minimal

    self.titleLabel.font = self.displayFont(size: 40, textStyle: .largeTitle)
    self.subtitleLabel.font = self.displayFont(size: 20, textStyle: .body)
    self.accentLabel.font = self.displayFont(size: 20, textStyle: .body)

    var themeConfiguration = UIButton.Configuration.glass()
    themeConfiguration.image = UIImage(named: "HomeTheme")?.withRenderingMode(.alwaysTemplate)
    themeConfiguration.baseForegroundColor = .label
    themeConfiguration.cornerStyle = .capsule
    themeConfiguration.contentInsets = .zero
    self.themeButton.configuration = themeConfiguration
    self.themeButton.accessibilityLabel = "테마 선택"
    self.themeButton.showsMenuAsPrimaryAction = true
    self.updateThemeMenu()

    var randomConfiguration = UIButton.Configuration.prominentGlass()
    randomConfiguration.baseBackgroundColor = self.brandColor
    randomConfiguration.baseForegroundColor = .white
    self.randomButton.configuration = self.planningButtonConfiguration(
      randomConfiguration,
      title: "다 랜덤으로 할래요!"
    )

    var startConfiguration = UIButton.Configuration.glass()
    startConfiguration.baseForegroundColor = .label
    self.startButton.configuration = self.planningButtonConfiguration(
      startConfiguration,
      title: "직접 거리/카테고리 선택 할게요"
    )
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    self.navigationController?.setNavigationBarHidden(true, animated: animated)
    self.applyTabBarStyle()
    self.updateThemeMenu()
  }

  private func displayFont(size: CGFloat, textStyle: UIFont.TextStyle) -> UIFont {
    let font = UIFont(name: "Jua-Regular", size: size) ?? .systemFont(ofSize: size, weight: .bold)
    return UIFontMetrics(forTextStyle: textStyle).scaledFont(for: font)
  }

  private func planningButtonConfiguration(
    _ base: UIButton.Configuration,
    title: String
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
      let font = UIFont(name: "AppleSDGothicNeo-Bold", size: 16)
        ?? .systemFont(ofSize: 16, weight: .bold)
      attributes.font = UIFontMetrics(forTextStyle: .body).scaledFont(for: font)
      return attributes
    }
    return configuration
  }

  private func applyTabBarStyle() {
    guard let controller = self.tabBarController else { return }

    controller.tabBar.tintColor = self.brandColor
    if let recentRoutes = controller.viewControllers?.first(where: { child in
      let root = (child as? UINavigationController)?.viewControllers.first ?? child
      return root is RecentRoutesViewController
    }) {
      recentRoutes.tabBarItem.title = "최근 경로"
      recentRoutes.tabBarItem.image = UIImage(named: "HomeRecentTab")
    }

    let appearance = controller.tabBar.standardAppearance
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
    var draft = PlanningDraft()
    guard let radius = PlanningDraft.availableRadiiMeters.randomElement() else { return }

    let categories = PlaceCategory.allCases.shuffled()
    let count = Int.random(in: 1...categories.count)
    draft.setRadius(radius)
    draft.setCategories(Array(categories.prefix(count)))
    self.openSearchFilters(draft: draft)
  }

  @IBAction private func startButtonDidTap(_ sender: UIButton) {
    self.openSearchFilters(draft: PlanningDraft())
  }

  private func openSearchFilters(draft: PlanningDraft) {
    let storyboard = UIStoryboard(name: "SearchFilters", bundle: nil)
    guard let filters = storyboard.instantiateInitialViewController()
      as? SearchFiltersViewController
    else { return }

    filters.draft = draft
    filters.hidesBottomBarWhenPushed = true
    if let navigationController = self.navigationController {
      navigationController.pushViewController(filters, animated: true)
    } else {
      let navigationController = UINavigationController(rootViewController: filters)
      navigationController.modalPresentationStyle = .fullScreen
      self.present(navigationController, animated: true)
    }
  }
}
