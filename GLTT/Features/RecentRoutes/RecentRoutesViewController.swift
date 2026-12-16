import UIKit

final class RecentRoutesViewController: UIViewController {
  /// 경로 설정 화면에서 저장된 일정을 받을 준비가 되면 연결한다.
  var onSelectRoute: ((RoutePlan) -> Void)?

  private let header = UIView()
  private let editButton = UIButton(type: .system)
  private let countBadge = UILabel()
  private let headingLabel = UILabel()
  private let subtitleRow = UIStackView()
  private var hasLoadedRoutes = false
  private var hasLoadError = false
  private let tableView = UITableView(frame: .zero, style: .plain)
  private let emptyStack = UIStackView()
  private let emptyLabel = UILabel()
  private let emptyButton = UIButton(type: .system)
  private let footerStack = UIStackView()
  private var tableBottom: NSLayoutConstraint?
  private let deleteButton = UIButton(type: .system)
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
    self.header.translatesAutoresizingMaskIntoConstraints = false
    self.view.addSubview(self.header)

    self.headingLabel.text = "최근 경로"
    self.headingLabel.font = UIFont(name: "Jua-Regular", size: 22) ?? .systemFont(ofSize: 22, weight: .bold)
    self.headingLabel.textColor = RecentRouteStyle.ink
    self.headingLabel.adjustsFontForContentSizeCategory = true
    let subtitle = UILabel()
    subtitle.text = "최대 10개까지 보관돼요"
    subtitle.font = .preferredFont(forTextStyle: .subheadline)
    subtitle.textColor = .secondaryLabel
    subtitle.adjustsFontForContentSizeCategory = true
    self.countBadge.font = .systemFont(ofSize: 12, weight: .bold)
    self.countBadge.textColor = RecentRouteStyle.brandText
    self.countBadge.backgroundColor = RecentRouteStyle.tint
    self.countBadge.textAlignment = .center
    self.countBadge.layer.cornerRadius = 10
    self.countBadge.clipsToBounds = true
    self.countBadge.setContentHuggingPriority(.required, for: .horizontal)
    self.subtitleRow.addArrangedSubview(subtitle)
    self.subtitleRow.addArrangedSubview(self.countBadge)
    self.subtitleRow.alignment = .center
    self.subtitleRow.spacing = 8
    let heading = UIStackView(arrangedSubviews: [self.headingLabel, self.subtitleRow])
    heading.axis = .vertical
    heading.spacing = 4
    heading.translatesAutoresizingMaskIntoConstraints = false
    self.header.addSubview(heading)

    var editStyle = UIButton.Configuration.tinted()
    editStyle.baseBackgroundColor = .systemGray5
    editStyle.baseForegroundColor = RecentRouteStyle.ink
    editStyle.cornerStyle = .capsule
    editStyle.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 14, bottom: 8, trailing: 14)
    self.editButton.configuration = editStyle
    self.editButton.addTarget(self, action: #selector(self.editDidTap), for: .touchUpInside)
    self.editButton.translatesAutoresizingMaskIntoConstraints = false
    self.header.addSubview(self.editButton)
    NSLayoutConstraint.activate([
      self.editButton.topAnchor.constraint(equalTo: self.header.topAnchor, constant: 4),
      self.editButton.trailingAnchor.constraint(equalTo: self.header.trailingAnchor, constant: -20),
      heading.topAnchor.constraint(equalTo: self.editButton.bottomAnchor, constant: 10),
      heading.leadingAnchor.constraint(equalTo: self.header.leadingAnchor, constant: 20),
      heading.trailingAnchor.constraint(equalTo: self.header.trailingAnchor, constant: -20),
      heading.bottomAnchor.constraint(equalTo: self.header.bottomAnchor, constant: -16)
    ])

    self.tableView.translatesAutoresizingMaskIntoConstraints = false
    self.tableView.dataSource = self
    self.tableView.delegate = self
    self.tableView.backgroundColor = .clear
    self.tableView.separatorStyle = .none
    self.tableView.contentInsetAdjustmentBehavior = .never
    self.tableView.register(RecentRouteCardCell.self, forCellReuseIdentifier: "route")
    self.tableView.rowHeight = UITableView.automaticDimension
    self.tableView.estimatedRowHeight = 126
    self.view.addSubview(self.tableView)

    self.emptyLabel.text = String(localized: "최근 경로가 없습니다. 새로운 일정을 생성해보세요.")
    self.emptyLabel.textColor = .secondaryLabel
    self.emptyLabel.font = .preferredFont(forTextStyle: .body)
    self.emptyLabel.adjustsFontForContentSizeCategory = true
    self.emptyLabel.numberOfLines = 0
    self.emptyLabel.textAlignment = .center
    self.emptyButton.setTitle(String(localized: "일정 만들기"), for: .normal)
    self.emptyButton.addTarget(self, action: #selector(self.createScheduleDidTap), for: .touchUpInside)
    self.emptyStack.axis = .vertical
    self.emptyStack.alignment = .center
    self.emptyStack.spacing = 16
    self.emptyStack.translatesAutoresizingMaskIntoConstraints = false
    self.emptyStack.addArrangedSubview(self.emptyLabel)
    self.emptyStack.addArrangedSubview(self.emptyButton)
    self.view.addSubview(self.emptyStack)

    var deleteStyle = UIButton.Configuration.filled()
    deleteStyle.baseBackgroundColor = RecentRouteStyle.orange
    deleteStyle.baseForegroundColor = .white
    deleteStyle.cornerStyle = .capsule
    self.deleteButton.configuration = deleteStyle
    self.deleteButton.addTarget(self, action: #selector(self.deleteDidTap), for: .touchUpInside)
    self.deleteButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 54).isActive = true
    self.footerStack.axis = .vertical
    self.footerStack.translatesAutoresizingMaskIntoConstraints = false
    self.footerStack.addArrangedSubview(self.deleteButton)
    self.view.addSubview(self.footerStack)

    self.tableBottom = self.tableView.bottomAnchor.constraint(
      equalTo: self.view.safeAreaLayoutGuide.bottomAnchor
    )
    self.tableBottom?.isActive = true
    NSLayoutConstraint.activate([
      self.header.topAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.topAnchor),
      self.header.leadingAnchor.constraint(equalTo: self.view.leadingAnchor),
      self.header.trailingAnchor.constraint(equalTo: self.view.trailingAnchor),
      self.tableView.topAnchor.constraint(equalTo: self.header.bottomAnchor),
      self.tableView.leadingAnchor.constraint(equalTo: self.view.leadingAnchor),
      self.tableView.trailingAnchor.constraint(equalTo: self.view.trailingAnchor),
      self.emptyStack.centerYAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.centerYAnchor),
      self.emptyStack.leadingAnchor.constraint(equalTo: self.view.layoutMarginsGuide.leadingAnchor),
      self.emptyStack.trailingAnchor.constraint(equalTo: self.view.layoutMarginsGuide.trailingAnchor),
      self.footerStack.leadingAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.leadingAnchor, constant: 20),
      self.footerStack.trailingAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.trailingAnchor, constant: -20),
      self.footerStack.bottomAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
    ])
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
        self.routes = routes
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
    self.emptyStack.isHidden = self.isLoading || !self.routes.isEmpty
      || (!self.hasLoadedRoutes && !self.hasLoadError)
    self.emptyLabel.text = self.hasLoadError && self.routes.isEmpty
      ? String(localized: "최근 경로를 불러오지 못했습니다. 다시 시도해주세요.")
      : String(localized: "최근 경로가 없습니다. 새로운 일정을 생성해보세요.")
    self.emptyButton.setTitle(
      self.hasLoadError ? String(localized: "다시 시도") : String(localized: "일정 만들기"),
      for: .normal
    )
    self.tableView.isHidden = self.routes.isEmpty
    self.tableView.isUserInteractionEnabled = !self.isLoading
    self.footerStack.isHidden = !self.isEditingRoutes
    self.tableBottom?.constant = self.isEditingRoutes ? -70 : 0
    self.tabBarController?.tabBar.isHidden = self.isEditingRoutes
    self.editButton.isHidden = self.routes.isEmpty
    self.editButton.setTitle(self.isEditingRoutes ? "완료" : "편집", for: .normal)
    self.editButton.isEnabled = !self.isLoading
    self.countBadge.text = "  저장된 경로 \(self.routes.count)개  "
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
      self.tabBarController?.selectedIndex = 0
    }
  }

  @objc private func deleteDidTap() {
    let alert = UIAlertController(
      title: String(localized: "선택한 경로를 삭제할까요?"),
      message: nil,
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
      ? .systemBackground
      : UIColor(red: 1, green: 0.98, blue: 0.953, alpha: 1)
  }
  static let ink = UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? .label
      : UIColor(red: 0.122, green: 0.118, blue: 0.133, alpha: 1)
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

private final class RecentRouteCardCell: UITableViewCell {
  private let card = UIView()
  private let dateLabel = UILabel()
  private let routeLabel = UILabel()
  private let metaLabel = UILabel()
  private let indicator = UIImageView()
  private let checkbox = UIImageView()
  private var cardLeading: NSLayoutConstraint?

  override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
    super.init(style: style, reuseIdentifier: reuseIdentifier)
    self.backgroundColor = .clear
    self.contentView.backgroundColor = .clear
    self.selectionStyle = .none
    self.card.backgroundColor = .systemBackground
    self.card.layer.cornerRadius = 20
    self.card.layer.borderWidth = 1
    self.card.layer.borderColor = UIColor.separator.withAlphaComponent(0.2).cgColor
    self.card.translatesAutoresizingMaskIntoConstraints = false
    self.contentView.addSubview(self.card)
    self.checkbox.translatesAutoresizingMaskIntoConstraints = false
    self.checkbox.contentMode = .center
    self.checkbox.layer.cornerRadius = 12
    self.checkbox.clipsToBounds = true
    self.contentView.addSubview(self.checkbox)
    self.cardLeading = self.card.leadingAnchor.constraint(equalTo: self.contentView.leadingAnchor, constant: 20)
    self.cardLeading?.isActive = true
    NSLayoutConstraint.activate([
      self.checkbox.leadingAnchor.constraint(equalTo: self.contentView.leadingAnchor, constant: 20),
      self.checkbox.centerYAnchor.constraint(equalTo: self.card.centerYAnchor),
      self.checkbox.widthAnchor.constraint(equalToConstant: 24),
      self.checkbox.heightAnchor.constraint(equalToConstant: 24)
    ])

    self.dateLabel.font = .systemFont(ofSize: 12)
    self.dateLabel.textColor = .secondaryLabel
    self.routeLabel.font = .systemFont(ofSize: 17, weight: .semibold)
    self.routeLabel.textColor = RecentRouteStyle.ink
    self.routeLabel.lineBreakMode = .byTruncatingTail
    self.metaLabel.font = .systemFont(ofSize: 12, weight: .bold)
    self.metaLabel.textColor = .secondaryLabel
    self.metaLabel.backgroundColor = .tertiarySystemFill
    self.metaLabel.layer.cornerRadius = 10
    self.metaLabel.clipsToBounds = true
    self.indicator.tintColor = .secondaryLabel
    self.indicator.contentMode = .scaleAspectFit
    self.indicator.widthAnchor.constraint(equalToConstant: 20).isActive = true
    self.indicator.heightAnchor.constraint(equalToConstant: 20).isActive = true
    let top = UIStackView(arrangedSubviews: [self.dateLabel, self.indicator])
    top.alignment = .center
    let metaRow = UIStackView(arrangedSubviews: [self.metaLabel, UIView()])
    let stack = UIStackView(arrangedSubviews: [top, self.routeLabel, metaRow])
    stack.axis = .vertical
    stack.spacing = 8
    stack.translatesAutoresizingMaskIntoConstraints = false
    self.card.addSubview(stack)
    NSLayoutConstraint.activate([
      self.card.trailingAnchor.constraint(equalTo: self.contentView.trailingAnchor, constant: -20),
      self.card.topAnchor.constraint(equalTo: self.contentView.topAnchor),
      self.card.bottomAnchor.constraint(equalTo: self.contentView.bottomAnchor, constant: -10),
      self.card.heightAnchor.constraint(greaterThanOrEqualToConstant: 116),
      stack.leadingAnchor.constraint(equalTo: self.card.leadingAnchor, constant: 16),
      stack.trailingAnchor.constraint(equalTo: self.card.trailingAnchor, constant: -16),
      stack.centerYAnchor.constraint(equalTo: self.card.centerYAnchor),
      stack.topAnchor.constraint(greaterThanOrEqualTo: self.card.topAnchor, constant: 12),
      stack.bottomAnchor.constraint(lessThanOrEqualTo: self.card.bottomAnchor, constant: -12)
    ])
  }

  required init?(coder: NSCoder) {
    fatalError("스토리보드 초기화는 지원하지 않습니다.")
  }

  func configure(route: SavedRoute, editing: Bool, selected: Bool) {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ko_KR")
    formatter.dateFormat = "yyyy.MM.dd (EEEEE)"
    self.dateLabel.text = formatter.string(from: route.createdAt)
    self.routeLabel.text = route.plan.stops.map(\.name).joined(separator: " → ")
    self.metaLabel.text = "  \(route.plan.transportMode.displayName) · \(route.plan.stops.count)곳  "
    self.cardLeading?.constant = editing ? 56 : 20
    self.checkbox.isHidden = !editing
    self.checkbox.image = editing && selected ? UIImage(systemName: "checkmark") : nil
    self.checkbox.tintColor = .white
    self.checkbox.backgroundColor = editing && selected ? RecentRouteStyle.orange : .clear
    self.checkbox.layer.borderWidth = editing && !selected ? 1.5 : 0
    self.checkbox.layer.borderColor = UIColor.systemGray3.cgColor
    self.indicator.image = UIImage(systemName: "chevron.right")
    self.indicator.isHidden = editing
    self.indicator.tintColor = .secondaryLabel
    self.card.layer.borderWidth = editing && selected ? 2 : 1
    self.card.layer.borderColor = editing && selected
      ? RecentRouteStyle.orange.cgColor
      : UIColor.separator.withAlphaComponent(0.2).resolvedColor(with: self.traitCollection).cgColor
    self.accessibilityTraits = selected && editing ? [.button, .selected] : [.button]
  }
}
