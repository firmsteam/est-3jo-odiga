import UIKit

final class HomeViewController: UIViewController {
  @IBOutlet private weak var themeButton: UIButton!
  @IBOutlet private weak var illustrationView: UIImageView!
  @IBOutlet private weak var startButton: UIButton!

  private let themeStore = ThemeStore()

  override func viewDidLoad() {
    super.viewDidLoad()

    self.navigationItem.backButtonDisplayMode = .minimal

    self.themeButton.accessibilityLabel = "테마 선택"
    self.themeButton.showsMenuAsPrimaryAction = true
    self.updateThemeMenu()

    self.illustrationView.image = UIImage(systemName: "dice.fill")
    self.illustrationView.tintColor = .systemOrange
    self.illustrationView.isAccessibilityElement = false

    var configuration = UIButton.Configuration.filled()
    configuration.title = "시작하기"
    configuration.cornerStyle = .large
    configuration.contentInsets = .init(top: 14, leading: 16, bottom: 14, trailing: 16)
    configuration.baseBackgroundColor = .systemOrange
    configuration.baseForegroundColor = .black
    self.startButton.configuration = configuration
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    self.navigationController?.setNavigationBarHidden(true, animated: animated)
    self.updateThemeMenu()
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
    self.themeButton.menu = UIMenu(title: "테마 선택", children: actions)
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
    self.openSearchFilters(draft: draft, automaticallyContinues: true)
  }

  @IBAction private func startButtonDidTap(_ sender: UIButton) {
    self.openSearchFilters(draft: PlanningDraft(), automaticallyContinues: false)
  }

  private func openSearchFilters(draft: PlanningDraft, automaticallyContinues: Bool) {
    let storyboard = UIStoryboard(name: "SearchFilters", bundle: nil)
    guard let filters = storyboard.instantiateInitialViewController()
      as? SearchFiltersViewController
    else { return }

    filters.draft = draft
    filters.automaticallyContinuesWhenLocated = automaticallyContinues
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
