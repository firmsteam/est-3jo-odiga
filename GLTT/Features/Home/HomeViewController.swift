import UIKit

final class HomeViewController: UIViewController {
  private enum Layout {
    static let visualSize: CGFloat = 300
    static let buttonHeight: CGFloat = 52
    static let tabBarWidth: CGFloat = 200
    static let tabBarHeight: CGFloat = 54
  }

  private enum Color {
    static let brand = UIColor(red: 1, green: 138 / 255, blue: 31 / 255, alpha: 1)
    static let canvas = UIColor { traits in
      traits.userInterfaceStyle == .dark
        ? UIColor(red: 31 / 255, green: 30 / 255, blue: 34 / 255, alpha: 1)
        : UIColor(red: 1, green: 250 / 255, blue: 243 / 255, alpha: 1)
    }
    static let primaryText = UIColor { traits in
      traits.userInterfaceStyle == .dark
        ? .white
        : UIColor(red: 31 / 255, green: 30 / 255, blue: 34 / 255, alpha: 1)
    }
    static let selectedTab = UIColor { traits in
      traits.userInterfaceStyle == .dark
        ? UIColor(white: 1, alpha: 0.12)
        : UIColor(red: 242 / 255, green: 240 / 255, blue: 238 / 255, alpha: 1)
    }
  }

  private let themeStore = ThemeStore()
  private let themeButton = UIButton(type: .system)

  override func viewDidLoad() {
    super.viewDidLoad()
    self.configureViewHierarchy()
    self.configureThemeMenu()
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    self.configureThemeMenu()
  }

  private func configureViewHierarchy() {
    self.view.backgroundColor = Color.canvas
    self.configureThemeButton()
    self.configureMascot()
    self.configureIntroduction()
    self.configureActions()
    self.configureTabBar()
  }

  private func configureThemeButton() {
    var configuration = UIButton.Configuration.glass()
    configuration.image = UIImage(named: "ThemeIcon")
    configuration.contentInsets = .zero
    self.themeButton.configuration = configuration
    self.themeButton.accessibilityLabel = "테마 선택"
    self.themeButton.translatesAutoresizingMaskIntoConstraints = false
    self.view.addSubview(self.themeButton)

    NSLayoutConstraint.activate([
      self.themeButton.topAnchor.constraint(
        equalTo: self.view.safeAreaLayoutGuide.topAnchor,
        constant: 3
      ),
      self.themeButton.leadingAnchor.constraint(equalTo: self.view.leadingAnchor, constant: 16),
      self.themeButton.widthAnchor.constraint(equalToConstant: 44),
      self.themeButton.heightAnchor.constraint(equalToConstant: 44)
    ])
  }

  private func configureMascot() {
    let visualView = UIView()
    visualView.translatesAutoresizingMaskIntoConstraints = false
    self.view.addSubview(visualView)

    let elements: [(String, CGRect)] = [
      ("HomeEllipseLarge", CGRect(x: 0, y: 0, width: 300, height: 300)),
      ("HomeEllipseInner", CGRect(x: 50, y: 50, width: 200, height: 200)),
      ("HomeDotOrange", CGRect(x: 7.5, y: 20, width: 14, height: 14)),
      ("HomeDotCyan", CGRect(x: 271.5, y: 86, width: 10, height: 10)),
      ("HomeDotGreen", CGRect(x: 253.5, y: 0, width: 8, height: 8)),
      ("HomeDotYellow", CGRect(x: 23.5, y: 238, width: 8, height: 8)),
      ("HomeMascot", CGRect(x: 20, y: 30, width: 230, height: 200))
    ]

    for (assetName, frame) in elements {
      let imageView = UIImageView(image: UIImage(named: assetName))
      imageView.contentMode = .scaleAspectFit
      imageView.frame = frame
      visualView.addSubview(imageView)
    }
    visualView.isAccessibilityElement = true
    visualView.accessibilityLabel = "귤 캐릭터 뚱땅이"

    NSLayoutConstraint.activate([
      visualView.topAnchor.constraint(equalTo: self.view.topAnchor, constant: 158),
      visualView.centerXAnchor.constraint(equalTo: self.view.centerXAnchor),
      visualView.widthAnchor.constraint(equalToConstant: Layout.visualSize),
      visualView.heightAnchor.constraint(equalToConstant: Layout.visualSize)
    ])
  }

  private func configureIntroduction() {
    let titleLabel = UILabel()
    titleLabel.text = "귤렁뚱땅"
    titleLabel.font = UIFont(name: "Jua-Regular", size: 40)
      ?? .systemFont(ofSize: 40, weight: .bold)
    titleLabel.textColor = Color.brand
    titleLabel.textAlignment = .center
    titleLabel.adjustsFontForContentSizeCategory = true

    let subtitleLabel = UILabel()
    subtitleLabel.text = "어디 갈지 고민될 땐,\n일단 귤려보세요!"
    subtitleLabel.font = UIFont(name: "Pretendard-Bold", size: 19)
      ?? .systemFont(ofSize: 19, weight: .bold)
    subtitleLabel.textColor = Color.primaryText
    subtitleLabel.textAlignment = .center
    subtitleLabel.numberOfLines = 2
    subtitleLabel.adjustsFontForContentSizeCategory = true

    let stackView = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
    stackView.axis = .vertical
    stackView.alignment = .fill
    stackView.spacing = 10
    stackView.translatesAutoresizingMaskIntoConstraints = false
    self.view.addSubview(stackView)

    NSLayoutConstraint.activate([
      stackView.topAnchor.constraint(equalTo: self.view.topAnchor, constant: 464),
      stackView.centerXAnchor.constraint(equalTo: self.view.centerXAnchor),
      stackView.widthAnchor.constraint(
        equalTo: self.view.widthAnchor,
        constant: -49
      )
    ])
  }

  private func configureActions() {
    let randomButton = self.makeActionButton(title: "다 랜덤으로 할래요! 🎲")
    randomButton.addTarget(
      self,
      action: #selector(self.randomStartButtonDidTap(_:)),
      for: .touchUpInside
    )
    randomButton.accessibilityHint =
      "무작위 탐색 조건으로 일정 만들기를 시작합니다"

    let customButton = self.makeActionButton(title: "직접 거리/카테고리 선택 할게요")
    customButton.addTarget(
      self,
      action: #selector(self.customStartButtonDidTap(_:)),
      for: .touchUpInside
    )
    customButton.accessibilityHint = "거리와 카테고리를 직접 선택합니다"

    for (button, top) in [(randomButton, CGFloat(637)), (customButton, CGFloat(701))] {
      self.view.addSubview(button)
      NSLayoutConstraint.activate([
        button.topAnchor.constraint(equalTo: self.view.topAnchor, constant: top),
        button.leadingAnchor.constraint(equalTo: self.view.leadingAnchor, constant: 20.5),
        button.trailingAnchor.constraint(equalTo: self.view.trailingAnchor, constant: -20.5),
        button.heightAnchor.constraint(equalToConstant: Layout.buttonHeight)
      ])
    }
  }

  private func makeActionButton(title: String) -> UIButton {
    let button = UIButton(type: .system)
    var configuration = UIButton.Configuration.prominentGlass()
    configuration.title = title
    configuration.baseBackgroundColor = Color.brand
    configuration.baseForegroundColor = .white
    configuration.cornerStyle = .capsule
    configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer {
      incoming in
      var outgoing = incoming
      outgoing.font = UIFont(name: "Pretendard-Bold", size: 16)
        ?? .systemFont(ofSize: 16, weight: .bold)
      return outgoing
    }
    button.configuration = configuration
    button.tintColor = Color.brand
    button.translatesAutoresizingMaskIntoConstraints = false
    return button
  }

  private func configureTabBar() {
    let glassEffect = UIGlassEffect(style: .regular)
    glassEffect.isInteractive = true
    let glassView = UIVisualEffectView(effect: glassEffect)
    glassView.layer.cornerRadius = Layout.tabBarHeight / 2
    glassView.clipsToBounds = true
    glassView.translatesAutoresizingMaskIntoConstraints = false
    self.view.addSubview(glassView)

    let homeTab = self.makeTabButton(
      title: "일정 만들기",
      imageName: "HomeTabIcon",
      isSelected: true
    )
    let recentTab = self.makeTabButton(
      title: "최근 경로",
      imageName: "RecentTabIcon",
      isSelected: false
    )
    recentTab.addTarget(
      self,
      action: #selector(self.recentRoutesButtonDidTap(_:)),
      for: .touchUpInside
    )

    let stackView = UIStackView(arrangedSubviews: [homeTab, recentTab])
    stackView.distribution = .fillEqually
    stackView.translatesAutoresizingMaskIntoConstraints = false
    glassView.contentView.addSubview(stackView)

    NSLayoutConstraint.activate([
      glassView.centerXAnchor.constraint(equalTo: self.view.centerXAnchor),
      glassView.bottomAnchor.constraint(equalTo: self.view.bottomAnchor, constant: -25),
      glassView.widthAnchor.constraint(equalToConstant: Layout.tabBarWidth),
      glassView.heightAnchor.constraint(equalToConstant: Layout.tabBarHeight),
      stackView.topAnchor.constraint(equalTo: glassView.contentView.topAnchor),
      stackView.leadingAnchor.constraint(equalTo: glassView.contentView.leadingAnchor),
      stackView.trailingAnchor.constraint(equalTo: glassView.contentView.trailingAnchor),
      stackView.bottomAnchor.constraint(equalTo: glassView.contentView.bottomAnchor)
    ])
  }

  private func makeTabButton(
    title: String,
    imageName: String,
    isSelected: Bool
  ) -> UIButton {
    let button = UIButton(type: .system)
    var configuration = UIButton.Configuration.plain()
    configuration.title = title
    configuration.image = UIImage(named: imageName)
    configuration.imagePlacement = .top
    configuration.imagePadding = 2
    configuration.baseForegroundColor = isSelected ? Color.brand : Color.primaryText
    configuration.background.backgroundColor = isSelected ? Color.selectedTab : .clear
    configuration.background.cornerRadius = Layout.tabBarHeight / 2
    configuration.contentInsets = .init(top: 5, leading: 0, bottom: 3, trailing: 0)
    configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer {
      incoming in
      var outgoing = incoming
      outgoing.font = UIFont(name: "Pretendard-Bold", size: 12)
        ?? .systemFont(ofSize: 12, weight: .bold)
      return outgoing
    }
    button.configuration = configuration
    button.accessibilityLabel = title
    button.accessibilityValue = isSelected ? "선택됨" : nil
    return button
  }

  @objc private func randomStartButtonDidTap(_ sender: UIButton) {
    var draft = PlanningDraft()
    if let radius = PlanningDraft.availableRadiiMeters.randomElement() {
      draft.setRadius(radius)
    }
    let categoryCount = Int.random(in: 1...PlaceCategory.allCases.count)
    draft.setCategories(Array(PlaceCategory.allCases.shuffled().prefix(categoryCount)))
    AppNavigator.shared.showSearchFilters(from: self, draft: draft)
  }

  @objc private func customStartButtonDidTap(_ sender: UIButton) {
    AppNavigator.shared.showSearchFilters(from: self)
  }

  @objc private func recentRoutesButtonDidTap(_ sender: UIButton) {
    AppNavigator.shared.showRecentRoutes(from: self)
  }

  private func configureThemeMenu() {
    let selectedTheme = self.themeStore.theme
    let actions = AppTheme.allCases.map { theme in
      UIAction(
        title: theme.displayName,
        state: theme == selectedTheme ? .on : .off
      ) { [weak self] _ in
        guard let self else { return }
        self.themeStore.apply(theme, to: self.view.window)
        self.configureThemeMenu()
      }
    }
    self.themeButton.menu = UIMenu(children: actions)
    self.themeButton.showsMenuAsPrimaryAction = true
  }
}
