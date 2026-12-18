import UIKit

final class RecentRoutesViewController: UIViewController {
  /// 경로 설정 화면에서 저장된 일정을 받을 준비가 되면 연결한다.
  var onSelectRoute: ((RoutePlan) -> Void)?

  @IBOutlet private weak var header: UIView!
  @IBOutlet private weak var editButton: UIButton!
  @IBOutlet private weak var countBadge: UILabel!
  @IBOutlet private weak var headingLabel: UILabel!
  @IBOutlet private weak var subtitleRow: UIStackView!
  @IBOutlet private weak var subtitleLabel: UILabel!
  @IBOutlet private weak var emptyTitle: UILabel!
  private var hasLoadedRoutes = false
  private var hasLoadError = false
  @IBOutlet private weak var tableView: UITableView!
  @IBOutlet private weak var emptyStack: UIStackView!
  @IBOutlet private weak var emptyLabel: UILabel!
  @IBOutlet private weak var emptyButton: UIButton!
  @IBOutlet private weak var footerStack: UIStackView!
  @IBOutlet private weak var tableBottom: NSLayoutConstraint!
  @IBOutlet private weak var editingTableBottom: NSLayoutConstraint!
  @IBOutlet private weak var deleteButton: UIButton!
  private var routes: [SavedRoute] = []
  private var selectedIDs: Set<UUID> = []
  private var isEditingRoutes = false
  private var isLoading = false
  private var loadTask: Task<Void, Never>?

  override func viewDidLoad() {
    super.viewDidLoad()
    self.configureView()
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    self.loadRoutes()
  }

  private func configureView() {
    self.title = String(localized: "최근 경로")
    self.view.backgroundColor = RecentRouteStyle.background

    self.headingLabel.text = "최근 경로"
    self.headingLabel.font = UIFont(name: "Jua-Regular", size: 22) ?? .systemFont(ofSize: 22, weight: .bold)
    self.headingLabel.textColor = RecentRouteStyle.ink
    self.headingLabel.adjustsFontForContentSizeCategory = true
    self.subtitleLabel.text = String(localized: "최대 10개까지 보관돼요")
    self.subtitleLabel.font = .preferredFont(forTextStyle: .caption1)
    self.subtitleLabel.textColor = .secondaryLabel
    self.subtitleLabel.adjustsFontForContentSizeCategory = true
    self.countBadge.font = .preferredFont(forTextStyle: .caption2)
    self.countBadge.textColor = RecentRouteStyle.brandText
    self.countBadge.backgroundColor = RecentRouteStyle.tint
    self.countBadge.textAlignment = .center
    self.countBadge.layer.cornerRadius = 10
    self.countBadge.clipsToBounds = true

    var editStyle = UIButton.Configuration.tinted()
    editStyle.baseBackgroundColor = RecentRouteStyle.controlBackground
    editStyle.baseForegroundColor = RecentRouteStyle.ink
    editStyle.cornerStyle = .capsule
    editStyle.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 14, bottom: 8, trailing: 14)
    self.editButton.configuration = editStyle
    self.editButton.addTarget(self, action: #selector(self.editDidTap), for: .touchUpInside)
    self.tableView.dataSource = self
    self.tableView.delegate = self
    self.tableView.backgroundColor = .clear
    self.tableView.separatorStyle = .none
    self.tableView.contentInsetAdjustmentBehavior = .never
    self.tableView.rowHeight = UITableView.automaticDimension
    self.tableView.estimatedRowHeight = 126

    self.emptyLabel.text = String(localized: "최근 경로가 없습니다. 새로운 일정을 생성해보세요.")
    self.emptyTitle.text = String(localized: "최근 경로가 없어요")
    self.emptyTitle.font = .preferredFont(forTextStyle: .headline)
    self.emptyTitle.textColor = RecentRouteStyle.ink
    self.emptyTitle.adjustsFontForContentSizeCategory = true
    self.emptyLabel.textColor = .secondaryLabel
    self.emptyLabel.font = .preferredFont(forTextStyle: .caption1)
    self.emptyLabel.adjustsFontForContentSizeCategory = true
    self.emptyLabel.numberOfLines = 0
    self.emptyLabel.textAlignment = .center
    var emptyStyle = UIButton.Configuration.filled()
    emptyStyle.baseBackgroundColor = RecentRouteStyle.orange
    emptyStyle.baseForegroundColor = .white
    emptyStyle.cornerStyle = .capsule
    self.emptyButton.configuration = emptyStyle
    self.emptyButton.setTitle(String(localized: "일정 생성"), for: .normal)
    self.emptyButton.addTarget(self, action: #selector(self.createScheduleDidTap), for: .touchUpInside)
    self.emptyStack.axis = .vertical
    self.emptyStack.alignment = .center
    self.emptyStack.spacing = 8

    var deleteStyle = UIButton.Configuration.filled()
    deleteStyle.baseBackgroundColor = RecentRouteStyle.orange
    deleteStyle.baseForegroundColor = .white
    deleteStyle.cornerStyle = .capsule
    self.deleteButton.configuration = deleteStyle
    self.deleteButton.addTarget(self, action: #selector(self.deleteDidTap), for: .touchUpInside)
    self.deleteButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 54).isActive = true
    self.footerStack.axis = .vertical

    self.updateState()
  }

  private func loadRoutes() {
    self.loadTask?.cancel()
    self.isLoading = true
    self.updateState()
    self.loadTask = Task { [weak self] in
      do {
        guard let appDelegate = UIApplication.shared.delegate as? AppDelegate else {
          throw StoreUnavailable()
        }
        let store = try await appDelegate.loadRecentRouteStore()
        let routes = try await store.fetchRecentRoutes()
        guard !Task.isCancelled, let self else { return }
        self.routes = Array(routes.prefix(10))
        self.hasLoadedRoutes = true
        self.hasLoadError = false
        self.isLoading = false
        if routes.isEmpty {
          self.isEditingRoutes = false
          self.selectedIDs.removeAll()
        }
        self.updateState()
      } catch {
        guard !Task.isCancelled, let self else { return }
        self.isLoading = false
        self.hasLoadError = true
        self.updateState()
        self.showError(String(localized: "최근 경로를 불러오지 못했습니다. 다시 시도해주세요."))
      }
    }
  }

  private func updateState() {
    let hasRoutes = !self.routes.isEmpty
    let showsEmptyState = !self.isLoading && !hasRoutes
      && (self.hasLoadedRoutes || self.hasLoadError)
    let showsEditing = self.isEditingRoutes && hasRoutes
    self.emptyStack.isHidden = !showsEmptyState
    self.emptyLabel.text = self.hasLoadError && self.routes.isEmpty
      ? String(localized: "최근 경로를 불러오지 못했습니다. 다시 시도해주세요.")
      : String(localized: "새로운 일정을 생성해보세요.")
    self.emptyButton.setTitle(
      self.hasLoadError ? String(localized: "다시 시도") : String(localized: "일정 생성"),
      for: .normal
    )
    self.emptyTitle.isHidden = self.hasLoadError
    self.tableView.isHidden = !hasRoutes
    self.tableView.isUserInteractionEnabled = !self.isLoading
    self.footerStack.isHidden = !showsEditing
    if showsEditing {
      self.tableBottom.priority = .defaultLow
      self.editingTableBottom.priority = UILayoutPriority(999)
    } else {
      self.editingTableBottom.priority = .defaultLow
      self.tableBottom.priority = UILayoutPriority(999)
    }
    self.tabBarController?.tabBar.isHidden = showsEditing
    self.editButton.isHidden = self.routes.isEmpty
    self.editButton.setTitle(self.isEditingRoutes ? "완료" : "편집", for: .normal)
    self.editButton.isEnabled = !self.isLoading
    self.countBadge.isHidden = self.routes.isEmpty
    self.countBadge.text = String(localized: "  저장된 경로 \(self.routes.count)개  ")
    self.headingLabel.text = self.isEditingRoutes ? "최근 경로 편집" : "최근 경로"
    self.subtitleRow.isHidden = self.isEditingRoutes
    let count = self.selectedIDs.count
    self.deleteButton.setTitle(String(localized: "삭제 (\(count))"), for: .normal)
    self.deleteButton.isEnabled = count > 0 && !self.isLoading
    self.tableView.reloadData()
  }

  @objc private func editDidTap() {
    self.isEditingRoutes.toggle()
    self.selectedIDs.removeAll()
    self.updateState()
  }

  @objc private func createScheduleDidTap() {
    if self.hasLoadError {
      self.loadRoutes()
    } else {
      if let tabBarController = self.tabBarController,
         let homeNavigation = HomeViewController.homeNavigationController(in: tabBarController)
      {
        homeNavigation.popToRootViewController(animated: false)
        tabBarController.selectedViewController = homeNavigation
      }
    }
  }

  @objc private func deleteDidTap() {
    let alert = UIAlertController(
      title: String(localized: "선택한 경로를 삭제할까요?"),
      message: String(localized: "선택한 경로 \(self.selectedIDs.count)개를 삭제해요. 삭제한 경로는 다시 불러올 수 없어요."),
      preferredStyle: .alert
    )
    alert.addAction(UIAlertAction(title: String(localized: "취소"), style: .cancel))
    alert.addAction(UIAlertAction(title: String(localized: "삭제"), style: .destructive) { [weak self] _ in
      self?.deleteSelectedRoutes()
    })
    self.present(alert, animated: true)
  }

  private func deleteSelectedRoutes() {
    let ids = self.selectedIDs
    self.isLoading = true
    self.updateState()
    Task { [weak self] in
      do {
        guard let appDelegate = UIApplication.shared.delegate as? AppDelegate else {
          throw StoreUnavailable()
        }
        let store = try await appDelegate.loadRecentRouteStore()
        try await store.deleteRoutes(ids: ids)
        guard let self else { return }
        self.selectedIDs.removeAll()
        self.loadRoutes()
      } catch {
        guard let self else { return }
        self.isLoading = false
        self.updateState()
        self.showError(String(localized: "경로를 삭제하지 못했습니다. 다시 시도해주세요."), retryDelete: true)
      }
    }
  }

  private func showError(_ message: String, retryDelete: Bool = false) {
    let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
    alert.addAction(UIAlertAction(title: String(localized: "확인"), style: .default))
    alert.addAction(UIAlertAction(title: String(localized: "다시 시도"), style: .default) { [weak self] _ in
      if retryDelete {
        self?.deleteSelectedRoutes()
      } else {
        self?.loadRoutes()
      }
    })
    self.present(alert, animated: true)
  }
}

private struct StoreUnavailable: Error {}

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
    cell.configure(route: route, editing: self.isEditingRoutes, selected: self.selectedIDs.contains(route.id))
    return cell
  }
}

// MARK: - UITableViewDelegate

extension RecentRoutesViewController: UITableViewDelegate {
  func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
    tableView.deselectRow(at: indexPath, animated: true)
    let route = self.routes[indexPath.row]
    if self.isEditingRoutes {
      if !self.selectedIDs.insert(route.id).inserted {
        self.selectedIDs.remove(route.id)
      }
      self.updateState()
    } else if let onSelectRoute = self.onSelectRoute {
      onSelectRoute(route.plan)
    } else {
      self.showError(String(localized: "경로 설정 화면을 아직 사용할 수 없습니다."))
    }
  }
}


// MARK: - 최근 경로 카드

private enum RecentRouteStyle {
  static let background = UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? UIColor(red: 0.07, green: 0.07, blue: 0.08, alpha: 1)
      : UIColor(red: 1, green: 0.98, blue: 0.953, alpha: 1)
  }
  static let ink = UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? .label
      : UIColor(red: 0.122, green: 0.118, blue: 0.133, alpha: 1)
  }
  static let card = UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? UIColor(red: 0.15, green: 0.15, blue: 0.17, alpha: 1)
      : .systemBackground
  }
  static let controlBackground = UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? .systemGray5
      : UIColor(red: 0.95, green: 0.94, blue: 0.93, alpha: 1)
  }
  static let cardBorder = UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? UIColor.white.withAlphaComponent(0.08)
      : UIColor(red: 0.92, green: 0.91, blue: 0.90, alpha: 1)
  }
  static let metaBackground = UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? .tertiarySystemFill
      : UIColor(red: 0.95, green: 0.95, blue: 0.95, alpha: 1)
  }
  static let orange = UIColor(red: 1, green: 0.541, blue: 0.122, alpha: 1)
  static let tint = UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? UIColor.systemOrange.withAlphaComponent(0.22)
      : UIColor(red: 1, green: 0.886, blue: 0.749, alpha: 1)
  }
  static let brandText = UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? .systemOrange
      : UIColor(red: 0.659, green: 0.278, blue: 0, alpha: 1)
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
    self.card.backgroundColor = RecentRouteStyle.card
    self.card.layer.cornerRadius = 20
    self.checkbox.layer.cornerRadius = 12
    self.checkbox.clipsToBounds = true
    self.dateLabel.font = .preferredFont(forTextStyle: .caption2)
    self.dateLabel.textColor = .secondaryLabel
    self.routeLabel.font = .preferredFont(forTextStyle: .subheadline)
    self.routeLabel.textColor = RecentRouteStyle.ink
    self.routeLabel.adjustsFontForContentSizeCategory = true
    self.routeLabel.numberOfLines = 0
    self.metaLabel.font = .preferredFont(forTextStyle: .caption2)
    self.metaLabel.textColor = .secondaryLabel
    self.metaLabel.backgroundColor = RecentRouteStyle.metaBackground
    self.metaLabel.setContentHuggingPriority(.required, for: .horizontal)
    self.metaLabel.layer.cornerRadius = 10
    self.metaLabel.clipsToBounds = true
    self.indicator.tintColor = .secondaryLabel
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    self.card.layer.borderColor = (self.isRouteSelected
      ? RecentRouteStyle.orange : RecentRouteStyle.cardBorder)
      .resolvedColor(with: self.traitCollection).cgColor
    self.checkbox.layer.borderColor = UIColor.systemGray3.resolvedColor(with: self.traitCollection).cgColor
  }

  func configure(route: SavedRoute, editing: Bool, selected: Bool) {
    let formatter = DateFormatter()
    formatter.locale = .current
    formatter.setLocalizedDateFormatFromTemplate("yyyyMMddEEE")
    self.dateLabel.text = formatter.string(from: route.createdAt)
    self.routeLabel.text = route.plan.stops.map(\.name).joined(separator: " → ")
    let mode = route.plan.transportMode.displayName
    let count = route.plan.stops.count
    self.metaLabel.text = String(localized: "  \(mode) · \(count)곳  ")
    self.cardLeading.constant = editing ? 56 : 20
    self.checkbox.isHidden = !editing
    self.checkbox.image = editing && selected ? UIImage(systemName: "checkmark") : nil
    self.checkbox.tintColor = .white
    self.checkbox.backgroundColor = editing && selected ? RecentRouteStyle.orange : .clear
    self.checkbox.layer.borderWidth = editing && !selected ? 1.5 : 0
    self.checkbox.layer.borderColor = UIColor.systemGray3.resolvedColor(with: self.traitCollection).cgColor
    self.indicator.isHidden = editing
    self.isRouteSelected = editing && selected
    self.card.layer.borderWidth = self.isRouteSelected ? 2 : 1
    self.setNeedsLayout()
    self.accessibilityTraits = selected && editing ? [.button, .selected] : [.button]
  }
}
