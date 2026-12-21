import UIKit

final class RecentRoutesViewController: UIViewController {
  @IBOutlet private weak var editButton: UIButton!
  @IBOutlet private weak var countBadge: UILabel!
  @IBOutlet private weak var headingLabel: UILabel!
  @IBOutlet private weak var subtitleRow: UIStackView!
  @IBOutlet private weak var subtitleLabel: UILabel!
  @IBOutlet private weak var emptyTitle: UILabel!
  @IBOutlet private weak var tableView: UITableView!
  @IBOutlet private weak var emptyIllustration: UIView!
  @IBOutlet private weak var emptyStack: UIStackView!
  @IBOutlet private weak var emptyLabel: UILabel!
  @IBOutlet private weak var emptyButton: RecentRouteActionButton!
  @IBOutlet private weak var footerStack: UIStackView!
  @IBOutlet private weak var tableBottom: NSLayoutConstraint!
  @IBOutlet private weak var editingTableBottom: NSLayoutConstraint!
  @IBOutlet private weak var deleteButton: RecentRouteActionButton!

  private enum Activity {
    case idle
    case loading
    case deleting
  }

  private let loadingIndicator = UIActivityIndicatorView(style: .large)
  private let routeTabs = UIVisualEffectView(effect: UIGlassEffect(style: .regular))
  private var activity = Activity.idle
  private var hasLoadedRoutes = false
  private var hasLoadError = false
  private var routes: [SavedRoute] = []
  private var selectedIDs: Set<UUID> = []
  private var isEditingRoutes = false
  private var loadTask: Task<Void, Never>?
  private var previousNavigationBarHidden: Bool?

  private var canDeleteRoutes: Bool {
    self.activity == .idle && self.isEditingRoutes && !self.selectedIDs.isEmpty
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    self.configureView()
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    if let wasHidden = self.previousNavigationBarHidden {
      self.navigationController?.setNavigationBarHidden(wasHidden, animated: animated)
      self.previousNavigationBarHidden = nil
    }
    self.tabBarController?.setTabBarHidden(true, animated: false)
    if self.activity != .deleting {
      self.loadRoutes()
    }
  }

  override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    self.tabBarController?.setTabBarHidden(false, animated: false)
  }

  private func configureView() {
    self.title = String(localized: "최근 경로")
    self.view.backgroundColor = .backgroundCanvas
    self.headingLabel.applyRouteFont(RecentRouteFont.title, color: .textPrimary, minimumHeight: 30)
    self.subtitleLabel.text = String(localized: "최대 10개까지 보관돼요")
    self.subtitleLabel.applyRouteFont(
      RecentRouteFont.body,
      color: .textSecondary,
      minimumHeight: 22
    )
    self.subtitleLabel.numberOfLines = 0
    self.countBadge.applyRouteFont(RecentRouteFont.badge, color: .textBrand)
    self.countBadge.backgroundColor = .brandTint
    self.configureEditButton()
    self.configureRouteTabs()
    self.editButton.addTarget(self, action: #selector(self.editDidTap), for: .touchUpInside)

    self.tableView.dataSource = self
    self.tableView.delegate = self
    self.tableView.backgroundColor = .clear
    self.tableView.separatorStyle = .none
    self.tableView.contentInsetAdjustmentBehavior = .never
    self.tableView.rowHeight = UITableView.automaticDimension
    self.tableView.estimatedRowHeight = 126

    self.emptyTitle.text = String(localized: "최근 경로가 없어요")
    self.emptyTitle.applyRouteFont(
      RecentRouteFont.emptyTitle,
      color: .textPrimary,
      minimumHeight: 22
    )
    self.emptyLabel.applyRouteFont(RecentRouteFont.body, color: .textSecondary, minimumHeight: 20)
    self.emptyStack.setCustomSpacing(2, after: self.emptyTitle)
    self.emptyButton.addTarget(
      self,
      action: #selector(self.createScheduleDidTap),
      for: .touchUpInside
    )
    self.deleteButton.addTarget(self, action: #selector(self.deleteDidTap), for: .touchUpInside)

    self.loadingIndicator.hidesWhenStopped = true
    self.loadingIndicator.color = .textPrimary
    self.loadingIndicator.backgroundColor = .secondarySystemBackground
    self.loadingIndicator.layer.cornerRadius = 14
    self.loadingIndicator.translatesAutoresizingMaskIntoConstraints = false
    self.view.addSubview(self.loadingIndicator)
    NSLayoutConstraint.activate([
      self.loadingIndicator.centerXAnchor.constraint(equalTo: self.tableView.centerXAnchor),
      self.loadingIndicator.centerYAnchor.constraint(equalTo: self.tableView.centerYAnchor),
      self.loadingIndicator.widthAnchor.constraint(equalToConstant: 64),
      self.loadingIndicator.heightAnchor.constraint(equalToConstant: 64)
    ])
    self.updateState()
  }

  private func configureEditButton() {
    var style = UIButton.Configuration.glass()
    style.cornerStyle = .capsule
    style.baseForegroundColor = .textPrimary
    style.contentInsets = .init(top: 8, leading: 12, bottom: 8, trailing: 12)
    style.titleTextAttributesTransformer = .init { attributes in
      var result = attributes
      result.font = UIFontMetrics.default.scaledFont(for: RecentRouteFont.button)
      return result
    }
    self.editButton.configuration = style
  }

  private func applyRoutes(_ routes: [SavedRoute]) {
    self.routes = Array(routes.prefix(10))
    self.selectedIDs.formIntersection(self.routes.map(\.id))
    if self.routes.isEmpty {
      self.isEditingRoutes = false
    }
  }

  private func loadRoutes() {
    self.loadTask?.cancel()
    self.activity = .loading
    self.updateState()
    self.loadTask = Task { [weak self] in
      do {
        guard let appDelegate = UIApplication.shared.delegate as? AppDelegate else {
          throw StoreUnavailable()
        }
        let store = try await appDelegate.loadRecentRouteStore()
        let routes = try await store.fetchRecentRoutes()
        guard !Task.isCancelled, let self else { return }
        self.applyRoutes(routes)
        self.hasLoadedRoutes = true
        self.hasLoadError = false
        self.activity = .idle
        self.updateState()
      } catch {
        guard !Task.isCancelled, let self else { return }
        self.activity = .idle
        self.hasLoadError = true
        self.updateState()
        self.showError(String(localized: "최근 경로를 불러오지 못했습니다. 다시 시도해주세요."))
      }
    }
  }

  private func updateState() {
    let isIdle = self.activity == .idle
    if isIdle {
      self.loadingIndicator.stopAnimating()
    } else {
      self.loadingIndicator.accessibilityLabel = self.activity == .deleting
        ? String(localized: "선택한 경로 삭제 중")
        : String(localized: "최근 경로 불러오는 중")
      self.loadingIndicator.startAnimating()
    }
    let hasRoutes = !self.routes.isEmpty
    let showsEmptyState = isIdle && !hasRoutes
      && (self.hasLoadedRoutes || self.hasLoadError)
    let showsEditing = self.isEditingRoutes && hasRoutes
    self.emptyStack.isHidden = !showsEmptyState
    self.emptyButton.isEnabled = showsEmptyState
    if showsEmptyState {
      self.configureEmptyMessage()
    }
    self.emptyButton.actionTitle = self.hasLoadError
      ? String(localized: "다시 시도")
      : String(localized: "일정 생성")
    self.emptyIllustration.isHidden = self.hasLoadError
    self.emptyTitle.isHidden = self.hasLoadError
    self.tableView.isHidden = !hasRoutes
    self.tableView.isUserInteractionEnabled = isIdle
    self.footerStack.isHidden = !showsEditing
    if showsEditing {
      self.tableBottom.priority = .defaultLow
      self.editingTableBottom.priority = UILayoutPriority(999)
    } else {
      self.editingTableBottom.priority = .defaultLow
      self.tableBottom.priority = UILayoutPriority(999)
    }
    self.routeTabs.isHidden = showsEditing
    self.editButton.setTitle(self.isEditingRoutes ? "완료" : "편집", for: .normal)
    self.editButton.isEnabled = isIdle && hasRoutes
    self.countBadge.isHidden = self.routes.isEmpty
    self.countBadge.text = String(localized: "저장된 경로 \(self.routes.count)개")
    self.headingLabel.text = self.isEditingRoutes ? "최근 경로 편집" : "최근 경로"
    // 안내 행의 높이를 유지해 편집 전환 시 첫 카드가 움직이지 않도록 한다.
    self.subtitleRow.alpha = showsEditing ? 0 : 1
    let count = self.selectedIDs.count
    self.deleteButton.actionTitle = String(localized: "삭제 (\(count))")
    self.deleteButton.isEnabled = self.canDeleteRoutes
    self.tableView.reloadData()
  }

  private func configureEmptyMessage() {
    if self.hasLoadError {
      self.emptyLabel.text = String(localized: "최근 경로를 불러오지 못했습니다. 다시 시도해주세요.")
      return
    }

    let message = String(localized: "새로운 일정을 생성해보세요.")
    let text = NSMutableAttributedString(
      string: message,
      attributes: [.foregroundColor: UIColor.textSecondary]
    )
    if let range = message.range(of: "새로운 일정") {
      text.addAttribute(
        .foregroundColor,
        value: UIColor.textPrimary,
        range: NSRange(range, in: message)
      )
    }
    self.emptyLabel.attributedText = text
  }

  @objc private func editDidTap() {
    guard self.activity == .idle, !self.routes.isEmpty else { return }
    self.isEditingRoutes.toggle()
    self.selectedIDs.removeAll()
    self.updateState()
  }

  @objc private func createScheduleDidTap() {
    guard self.activity == .idle, self.routes.isEmpty else { return }
    if self.hasLoadError {
      self.loadRoutes()
    } else {
      self.homeTabDidTap()
    }
  }

  @objc private func homeTabDidTap() {
    guard let tabs = self.tabBarController,
          let home = HomeViewController.homeNavigationController(in: tabs)
    else { return }
    home.popToRootViewController(animated: false)
    tabs.selectedViewController = home
  }

  @objc private func recentTabDidTap() {
    self.tableView.setContentOffset(.zero, animated: !UIAccessibility.isReduceMotionEnabled)
  }

  private func openSavedSearchFilters(plan: RoutePlan) {
    guard self.presentedViewController == nil else { return }
    if let navigation = self.navigationController, navigation.topViewController !== self {
      return
    }

    let storyboard = UIStoryboard(name: "SearchFilters", bundle: nil)
    guard let filters = storyboard.instantiateInitialViewController()
            as? SearchFiltersViewController
    else {
      self.showError(String(localized: "저장한 탐색 조건을 열 수 없습니다."))
      return
    }

    filters.configure(savedPlan: plan)
    filters.hidesBottomBarWhenPushed = true
    if let navigation = self.navigationController {
      self.previousNavigationBarHidden = navigation.isNavigationBarHidden
      navigation.pushViewController(filters, animated: true)
    } else {
      let navigation = UINavigationController(rootViewController: filters)
      filters.navigationItem.leftBarButtonItem = UIBarButtonItem(
        systemItem: .close,
        primaryAction: UIAction { [weak navigation] _ in navigation?.dismiss(animated: true) }
      )
      navigation.modalPresentationStyle = .fullScreen
      self.present(navigation, animated: true)
    }
  }

  @objc private func deleteDidTap() {
    guard self.canDeleteRoutes, self.presentedViewController == nil else { return }
    let selection = self.selectedIDs
    let alert = RecentRouteDeleteAlert(count: selection.count) { [weak self] in
      guard self?.selectedIDs == selection else { return }
      self?.deleteSelectedRoutes()
    }
    self.present(alert, animated: true)
  }

  private func deleteSelectedRoutes() {
    guard self.canDeleteRoutes else { return }
    let ids = self.selectedIDs
    self.activity = .deleting
    self.updateState()
    Task { [weak self] in
      do {
        guard let appDelegate = UIApplication.shared.delegate as? AppDelegate else {
          throw StoreUnavailable()
        }
        let store = try await appDelegate.loadRecentRouteStore()
        try await store.deleteRoutes(ids: ids)
        guard let self else { return }
        // 재조회가 실패하더라도 삭제가 확정된 경로는 다시 표시하지 않는다.
        self.applyRoutes(self.routes.filter { !ids.contains($0.id) })
        self.loadRoutes()
      } catch {
        guard let self else { return }
        self.activity = .idle
        self.updateState()
        self.showError(String(localized: "경로를 삭제하지 못했습니다. 다시 시도해주세요."), retryDelete: true)
      }
    }
  }

  private func showError(_ message: String, retryDelete: Bool = false) {
    let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
    alert.addAction(UIAlertAction(title: String(localized: "확인"), style: .default))
    let retry = UIAlertAction(
      title: String(localized: "다시 시도"),
      style: .default
    ) { [weak self] _ in
      if retryDelete {
        self?.deleteSelectedRoutes()
      } else {
        self?.loadRoutes()
      }
    }
    alert.addAction(retry)
    self.present(alert, animated: true)
  }
}

private struct StoreUnavailable: Error {}

// MARK: - 최근 경로 하단 탭

private extension RecentRoutesViewController {
  func configureRouteTabs() {
    let home = self.tabButton(
      title: HomeViewController.recommendationTabTitle,
      image: .homeRouteTab,
      selected: false
    )
    let recent = self.tabButton(title: "최근 경로", image: .homeRecentTab, selected: true)
    home.addTarget(self, action: #selector(self.homeTabDidTap), for: .touchUpInside)
    recent.addTarget(self, action: #selector(self.recentTabDidTap), for: .touchUpInside)
    let items = UIStackView(arrangedSubviews: [home, recent])
    items.distribution = .fillEqually
    items.translatesAutoresizingMaskIntoConstraints = false
    self.routeTabs.accessibilityTraits.insert(.tabBar)
    self.routeTabs.layer.cornerRadius = 31
    self.routeTabs.clipsToBounds = true
    self.routeTabs.translatesAutoresizingMaskIntoConstraints = false
    self.routeTabs.contentView.addSubview(items)
    self.view.addSubview(self.routeTabs)
    NSLayoutConstraint.activate([
      self.routeTabs.centerXAnchor.constraint(equalTo: self.view.centerXAnchor),
      self.routeTabs.bottomAnchor.constraint(equalTo: self.view.bottomAnchor, constant: -21),
      self.routeTabs.widthAnchor.constraint(equalToConstant: 208),
      self.routeTabs.heightAnchor.constraint(equalToConstant: 62),
      items.centerXAnchor.constraint(equalTo: self.routeTabs.contentView.centerXAnchor),
      items.centerYAnchor.constraint(equalTo: self.routeTabs.contentView.centerYAnchor),
      items.widthAnchor.constraint(equalToConstant: 200),
      items.heightAnchor.constraint(equalToConstant: 54)
    ])
  }

  func tabButton(title: String, image: UIImage, selected: Bool) -> UIButton {
    var style = UIButton.Configuration.plain()
    style.title = title
    style.image = image.withRenderingMode(.alwaysTemplate)
    style.imagePlacement = .top
    style.imagePadding = 2
    style.contentInsets = .init(top: 2, leading: 0, bottom: 0, trailing: 0)
    style.baseForegroundColor = selected ? .brandPrimary : .textPrimary
    style.titleTextAttributesTransformer = .init { attributes in
      var result = attributes
      result.font = RecentRouteFont.badge
      return result
    }
    style.background.backgroundColor = selected ? .backgroundSubtle : .clear
    style.cornerStyle = .capsule
    let button = UIButton(configuration: style)
    if selected {
      button.accessibilityTraits.insert(.selected)
    }
    return button
  }
}

// MARK: - UITableViewDataSource

extension RecentRoutesViewController: UITableViewDataSource {
  func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
    self.routes.count
  }

  func tableView(
    _ tableView: UITableView,
    cellForRowAt indexPath: IndexPath
  ) -> UITableViewCell {
    guard let cell = tableView.dequeueReusableCell(
      withIdentifier: "route", for: indexPath
    ) as? RecentRouteCardCell else { return UITableViewCell() }
    let route = self.routes[indexPath.row]
    cell.configure(
      route: route,
      editing: self.isEditingRoutes,
      selected: self.selectedIDs.contains(route.id)
    )
    return cell
  }
}

// MARK: - UITableViewDelegate

extension RecentRoutesViewController: UITableViewDelegate {
  func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
    guard self.activity == .idle, self.routes.indices.contains(indexPath.row) else { return }
    tableView.deselectRow(at: indexPath, animated: true)
    let route = self.routes[indexPath.row]
    if self.isEditingRoutes {
      if !self.selectedIDs.insert(route.id).inserted {
        self.selectedIDs.remove(route.id)
      }
      self.updateState()
    } else {
      self.openSavedSearchFilters(plan: route.plan)
    }
  }
}

// MARK: - 최근 경로 카드

enum RecentRouteFont {
  static let title = UIFont(name: "Jua-Regular", size: 22) ?? .boldSystemFont(ofSize: 22)
  static let emptyTitle = UIFont(name: "Jua-Regular", size: 18) ?? .boldSystemFont(ofSize: 18)
  static let body = gothic("SemiBold", size: 14)
  static let route = gothic("SemiBold", size: 17)
  static let date = gothic("Regular", size: 12)
  static let badge = gothic("Bold", size: 12)
  static let button = gothic("Bold", size: 16)
  static let alertTitle = gothic("Bold", size: 17)

  private static func gothic(_ weight: String, size: CGFloat) -> UIFont {
    UIFont(name: "AppleSDGothicNeo-\(weight)", size: size) ?? .systemFont(ofSize: size)
  }
}

private extension UILabel {
  func applyRouteFont(_ font: UIFont, color: UIColor, minimumHeight: CGFloat? = nil) {
    self.font = UIFontMetrics.default.scaledFont(for: font)
    self.adjustsFontSizeToFitWidth = false
    self.adjustsFontForContentSizeCategory = true
    self.textColor = color
    if let minimumHeight {
      let height = self.heightAnchor.constraint(greaterThanOrEqualToConstant: minimumHeight)
      height.priority = .init(999)
      height.isActive = true
    }
  }
}

final class RecentRouteBadgeLabel: UILabel {
  override var intrinsicContentSize: CGSize {
    let size = super.intrinsicContentSize
    return CGSize(width: size.width + 16, height: max(22, size.height + 6))
  }

  override func awakeFromNib() {
    super.awakeFromNib()
    self.textAlignment = .center
    self.layer.cornerRadius = 10
    self.clipsToBounds = true
  }
}

/// 글라스 효과가 다크 모드의 강조 버튼 글자색을 바꾸지 않도록 제목을 따로 표시한다.
final class RecentRouteActionButton: UIButton {
  private let caption = UILabel()

  var actionTitle: String? {
    get { self.caption.text }
    set {
      self.caption.text = newValue
      self.accessibilityLabel = newValue
    }
  }

  override func awakeFromNib() {
    super.awakeFromNib()
    var style = UIButton.Configuration.prominentGlass()
    style.cornerStyle = .capsule
    style.baseBackgroundColor = .brandPrimary
    self.configuration = style
    self.caption.applyRouteFont(RecentRouteFont.button, color: .textOnBrand)
    self.caption.translatesAutoresizingMaskIntoConstraints = false
    self.caption.isAccessibilityElement = false
    self.addSubview(self.caption)
    NSLayoutConstraint.activate([
      self.caption.centerXAnchor.constraint(equalTo: self.centerXAnchor),
      self.caption.centerYAnchor.constraint(equalTo: self.centerYAnchor),
      self.caption.leadingAnchor.constraint(
        greaterThanOrEqualTo: self.leadingAnchor,
        constant: 12
      ),
      self.caption.topAnchor.constraint(greaterThanOrEqualTo: self.topAnchor, constant: 8)
    ])
    self.configurationUpdateHandler = { [weak self] button in
      self?.caption.textColor = button.isEnabled ? .textOnBrand : .tertiaryLabel
    }
  }
}

final class RecentRouteCardCell: UITableViewCell {
  @IBOutlet private weak var card: UIView!
  @IBOutlet private weak var dateLabel: UILabel!
  @IBOutlet private weak var routeLabel: UILabel!
  @IBOutlet private weak var metaLabel: UILabel!
  @IBOutlet private weak var indicator: UIImageView!
  @IBOutlet private weak var checkbox: UIImageView!
  @IBOutlet private weak var cardLeading: NSLayoutConstraint!
  private var isRouteSelected = false

  override func awakeFromNib() {
    super.awakeFromNib()
    self.backgroundColor = .clear
    self.contentView.backgroundColor = .clear
    self.selectionStyle = .none
    self.card.backgroundColor = .backgroundSurface
    self.card.layer.cornerRadius = 20
    self.card.layer.cornerCurve = .circular
    self.checkbox.layer.cornerRadius = 12
    self.checkbox.clipsToBounds = true
    self.dateLabel.applyRouteFont(RecentRouteFont.date, color: .textTertiary, minimumHeight: 16)
    self.routeLabel.applyRouteFont(RecentRouteFont.route, color: .textPrimary, minimumHeight: 24)
    self.metaLabel.applyRouteFont(RecentRouteFont.badge, color: .textSecondary)
    self.metaLabel.backgroundColor = .backgroundSubtle
    self.indicator.image = UIImage(named: "RecentRouteChevron")
    self.indicator.tintColor = .textTertiary
    self.checkbox.tintColor = .textOnBrand
    self.registerForTraitChanges([UITraitUserInterfaceStyle.self]) {
      (cell: RecentRouteCardCell, _) in
      cell.setNeedsLayout()
    }
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let border: UIColor = self.isRouteSelected ? .brandPrimary : .borderSubtle
    self.card.layer.borderColor = border.resolvedColor(with: self.traitCollection).cgColor
    self.checkbox.layer.borderColor = UIColor.borderDefault
      .resolvedColor(with: self.traitCollection).cgColor
  }

  private static let dateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ko_KR")
    formatter.dateFormat = "yyyy.MM.dd (E)"
    return formatter
  }()

  func configure(route: SavedRoute, editing: Bool, selected: Bool) {
    self.dateLabel.text = Self.dateFormatter.string(from: route.createdAt)
    self.routeLabel.text = route.plan.stops.map(\.name).joined(separator: " → ")
    let mode = route.plan.transportMode.displayName
    let count = route.plan.stops.count
    self.metaLabel.text = String(localized: "\(mode) · \(count)곳")
    self.cardLeading.constant = editing ? 56 : 20
    self.checkbox.isHidden = !editing
    self.isRouteSelected = editing && selected
    self.checkbox.image = self.isRouteSelected ? UIImage(named: "RecentRouteCheck") : nil
    self.checkbox.backgroundColor = self.isRouteSelected ? .brandPrimary : .clear
    self.checkbox.layer.borderWidth = editing && !selected ? 1.5 : 0
    self.indicator.isHidden = editing
    self.card.layer.borderWidth = self.isRouteSelected ? 2 : 1
    let inset = 16 + self.card.layer.borderWidth
    self.card.directionalLayoutMargins = .init(top: 0, leading: inset, bottom: 0, trailing: inset)
    self.setNeedsLayout()
    self.accessibilityLabel = [self.dateLabel.text, self.routeLabel.text, self.metaLabel.text]
      .compactMap { $0 }
      .joined(separator: ", ")
    self.accessibilityTraits = self.isRouteSelected ? [.button, .selected] : [.button]
  }
}
