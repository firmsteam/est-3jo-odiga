import UIKit

final class RecentRoutesViewController: UIViewController {
  /// 경로 설정 화면에서 저장된 일정을 받을 준비가 되면 연결한다.
  var onSelectRoute: ((RoutePlan) -> Void)?

  private let header = UINavigationBar()
  private let headerItem = UINavigationItem(title: String(localized: "최근 경로"))
  private var hasLoadedRoutes = false
  private var hasLoadError = false
  private let tableView = UITableView(frame: .zero, style: .insetGrouped)
  private let emptyStack = UIStackView()
  private let emptyLabel = UILabel()
  private let emptyButton = UIButton(type: .system)
  private let footerStack = UIStackView()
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
    self.view.backgroundColor = .systemBackground
    self.header.translatesAutoresizingMaskIntoConstraints = false
    self.header.setItems([self.headerItem], animated: false)
    self.view.addSubview(self.header)

    self.tableView.translatesAutoresizingMaskIntoConstraints = false
    self.tableView.dataSource = self
    self.tableView.delegate = self
    self.tableView.register(UITableViewCell.self, forCellReuseIdentifier: "route")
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

    let notice = UILabel()
    notice.text = String(localized: "최근 경로는 최대 10개까지 저장되며, 초과 시 오래된 경로부터 삭제돼요.")
    notice.font = .preferredFont(forTextStyle: .footnote)
    notice.adjustsFontForContentSizeCategory = true
    notice.textColor = .secondaryLabel
    notice.numberOfLines = 0
    self.deleteButton.addTarget(self, action: #selector(self.deleteDidTap), for: .touchUpInside)
    self.footerStack.axis = .vertical
    self.footerStack.spacing = 8
    self.footerStack.translatesAutoresizingMaskIntoConstraints = false
    self.footerStack.addArrangedSubview(notice)
    self.footerStack.addArrangedSubview(self.deleteButton)
    self.view.addSubview(self.footerStack)

    NSLayoutConstraint.activate([
      self.header.topAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.topAnchor),
      self.header.leadingAnchor.constraint(equalTo: self.view.leadingAnchor),
      self.header.trailingAnchor.constraint(equalTo: self.view.trailingAnchor),
      self.tableView.topAnchor.constraint(equalTo: self.header.bottomAnchor),
      self.tableView.leadingAnchor.constraint(equalTo: self.view.leadingAnchor),
      self.tableView.trailingAnchor.constraint(equalTo: self.view.trailingAnchor),
      self.tableView.bottomAnchor.constraint(equalTo: self.footerStack.topAnchor),
      self.emptyStack.centerYAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.centerYAnchor),
      self.emptyStack.leadingAnchor.constraint(equalTo: self.view.layoutMarginsGuide.leadingAnchor),
      self.emptyStack.trailingAnchor.constraint(equalTo: self.view.layoutMarginsGuide.trailingAnchor),
      self.footerStack.leadingAnchor.constraint(equalTo: self.view.layoutMarginsGuide.leadingAnchor),
      self.footerStack.trailingAnchor.constraint(equalTo: self.view.layoutMarginsGuide.trailingAnchor),
      self.footerStack.bottomAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.bottomAnchor),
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
    self.tabBarController?.tabBar.isHidden = self.isEditingRoutes
    self.headerItem.rightBarButtonItem = self.routes.isEmpty ? nil : UIBarButtonItem(
      title: self.isEditingRoutes ? String(localized: "완료") : String(localized: "편집"),
      style: .plain,
      target: self,
      action: #selector(self.editDidTap)
    )
    self.headerItem.rightBarButtonItem?.isEnabled = !self.isLoading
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
    let cell = tableView.dequeueReusableCell(withIdentifier: "route", for: indexPath)
    let route = self.routes[indexPath.row]
    var content = cell.defaultContentConfiguration()
    content.text = route.createdAt.formatted(date: .abbreviated, time: .omitted)
    let names = route.plan.stops.map(\.name).joined(separator: " → ")
    let mode = route.plan.transportMode.displayName
    let count = route.plan.stops.count
    content.secondaryText = String(localized: "\(names)\n\(mode) · \(count)곳")
    content.secondaryTextProperties.numberOfLines = 0
    cell.contentConfiguration = content
    cell.accessoryType = self.isEditingRoutes
      ? (self.selectedIDs.contains(route.id) ? .checkmark : .none)
      : .disclosureIndicator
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
