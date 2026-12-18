//
//  RouteSetupViewController.swift
//  GLTT
//
//  Created by JiSop on 12/15/26.
//

import CoreLocation
import UIKit

final class RouteSetupViewController: UIViewController {

  @IBOutlet private weak var setupNavigationBar: UINavigationBar!
  @IBOutlet private weak var backButton: UIButton!
  @IBOutlet private weak var startButton: UIButton!
  @IBOutlet private weak var tableView: UITableView!
  @IBOutlet private weak var header: RouteSetupHeader!

  private let startActivityIndicator = UIActivityIndicatorView(style: .medium)

  private struct Stop {
    let place: Place
    let distance: Double?
    var categoryName: String? = nil
  }

  private var stops: [Stop] = []
  private var mode: TransportMode = .walking
  private var origin: Coordinate?
  private var isConfigured = false
  private var isSortedByDistance = false
  private var draggedPlaceID: String?
  private var pendingRoute: SavedRoute?
  private var isSavingRoute = false
  private var isVisible = false

  private static let routeGuidanceSegue = "showRouteGuidance"
  private static let defaultScheduleMinutes = 240

  private var routePlan: RoutePlan? {
    guard let schedule = TripSchedule(durationMinutes: Self.defaultScheduleMinutes) else {
      return nil
    }

    return RoutePlan(schedule: schedule, transportMode: self.mode, stops: self.stops.map(\.place))
  }

  // MARK: - Configuration

  /// 새 일정의 방문지를 출발 위치에서 가까운 순으로 표시한다.
  func configure(places: [Place], origin: Coordinate?) {
    self.isConfigured = true
    self.mode = .walking
    self.origin = origin.flatMap { $0.isValid ? $0 : nil }

    let start = self.origin.flatMap(Self.location(for:))
    let stops = places.map { place in
      let distance = Self.location(for: place.coordinate).flatMap { start?.distance(from: $0) }
      return Stop(place: place, distance: distance)
    }
    self.isSortedByDistance = start != nil
    self.stops = stops.sorted { ($0.distance ?? .infinity) < ($1.distance ?? .infinity) }

    if self.isViewLoaded {
      self.refresh()
    }
  }

  nonisolated private static func location(for coordinate: Coordinate) -> CLLocation? {
    guard coordinate.isValid else { return nil }
    return CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
  }

  override func viewDidLoad() {
    super.viewDidLoad()

    if !self.isConfigured {
      self.showSampleStops()
    }
    self.configureNavigationBar()
    self.configureStartButton()
    self.configureTableView()
    self.refresh()
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    self.isVisible = true
  }

  override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    self.isVisible = false
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()

    let width = self.tableView.bounds.width
    guard width > 0 else { return }
    let size = self.header.systemLayoutSizeFitting(
      CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
      withHorizontalFittingPriority: .required,
      verticalFittingPriority: .fittingSizeLevel
    )
    let frame = CGRect(origin: .zero, size: CGSize(width: width, height: ceil(size.height)))
    guard self.header.frame.size != frame.size else { return }
    self.header.frame = frame
    self.tableView.tableHeaderView = self.header
  }

  // MARK: - Views

  private func configureNavigationBar() {
    let appearance = UINavigationBarAppearance()
    appearance.configureWithTransparentBackground()
    appearance.titleTextAttributes = [
      .font: RouteSetupTypography.font("SemiBold", size: 17, style: .headline),
      .foregroundColor: UIColor(named: "textPrimary") ?? .label,
    ]
    self.setupNavigationBar.standardAppearance = appearance
    self.setupNavigationBar.scrollEdgeAppearance = appearance

    var configuration = UIButton.Configuration.glass()
    configuration.image = self.backButton.configuration?.image?.withRenderingMode(.alwaysTemplate)
    configuration.baseForegroundColor = UIColor(named: "iconPrimary")
    configuration.cornerStyle = .capsule
    configuration.contentInsets = .zero
    self.backButton.configuration = configuration
  }

  private func configureStartButton() {
    guard let button = self.startButton,
          let storyboardConfiguration = button.configuration
    else {
      return
    }

    var configuration = UIButton.Configuration.prominentGlass()
    configuration.baseBackgroundColor = storyboardConfiguration.baseBackgroundColor
    configuration.cornerStyle = storyboardConfiguration.cornerStyle
    configuration.buttonSize = storyboardConfiguration.buttonSize
    configuration.contentInsets = storyboardConfiguration.contentInsets
    button.configuration = configuration

    let title = UILabel()
    title.text = storyboardConfiguration.attributedTitle.map { String($0.characters) }
      ?? storyboardConfiguration.title
    title.font = RouteSetupTypography.font("Bold", size: 16, style: .body)
    title.textColor = UIColor(named: "textOnBrand") ?? .label
    title.textAlignment = .center
    title.numberOfLines = 0
    title.adjustsFontForContentSizeCategory = true
    title.isAccessibilityElement = false
    button.accessibilityLabel = title.text

    self.startActivityIndicator.color = title.textColor
    let content = UIStackView(arrangedSubviews: [self.startActivityIndicator, title])
    content.alignment = .center
    content.spacing = 8
    content.isUserInteractionEnabled = false
    content.translatesAutoresizingMaskIntoConstraints = false
    button.addSubview(content)
    NSLayoutConstraint.activate([
      content.centerXAnchor.constraint(equalTo: button.centerXAnchor),
      content.centerYAnchor.constraint(equalTo: button.centerYAnchor),
      content.leadingAnchor.constraint(greaterThanOrEqualTo: button.leadingAnchor, constant: 12),
      content.trailingAnchor.constraint(lessThanOrEqualTo: button.trailingAnchor, constant: -12),
      content.topAnchor.constraint(greaterThanOrEqualTo: button.topAnchor, constant: 12),
    ])
  }

  private func configureTableView() {
    self.tableView.contentInsetAdjustmentBehavior = .never
    self.tableView.dragDelegate = self
    self.tableView.dropDelegate = self
    self.tableView.dragInteractionEnabled = true
    self.header.onSelectMode = { [weak self] mode in
      guard let self, !self.isSavingRoute else { return }
      self.mode = mode
      self.header.selectMode(mode)
    }
  }

  private func refresh() {
    self.header.selectMode(self.mode)
    self.header.updateOrderHint(
      isEmpty: self.stops.isEmpty,
      canReorder: self.stops.count > 1,
      isSortedByDistance: self.isSortedByDistance
    )
    self.tableView.reloadData()
    self.updateSavingState()
    self.view.setNeedsLayout()
  }

  // MARK: - Route Saving

  @IBAction private func startGuidanceButtonDidTap() {
    guard self.isVisible,
          !self.isSavingRoute,
          !self.tableView.hasActiveDrag,
          let plan = self.routePlan
    else {
      return
    }

    guard let appDelegate = UIApplication.shared.delegate as? AppDelegate else {
      self.showSaveError()
      return
    }

    let route = self.pendingRoute.flatMap { $0.plan == plan ? $0 : nil } ?? SavedRoute(plan: plan)
    self.pendingRoute = route
    self.isSavingRoute = true
    self.updateSavingState()

    Task { [weak self] in
      do {
        let store = try await appDelegate.loadRecentRouteStore()
        let savedRoute = try await store.save(route)
        guard let self else { return }

        self.pendingRoute = nil
        self.isSavingRoute = false
        self.updateSavingState()
        if self.isVisible {
          self.performSegue(withIdentifier: Self.routeGuidanceSegue, sender: savedRoute.plan)
        }
      } catch {
        guard let self else { return }

        self.isSavingRoute = false
        self.updateSavingState()
        if self.isVisible {
          self.showSaveError()
        }
      }
    }
  }

  private func updateSavingState() {
    self.startButton.isEnabled = !self.isSavingRoute && self.routePlan != nil
    if self.isSavingRoute {
      self.startActivityIndicator.startAnimating()
    } else {
      self.startActivityIndicator.stopAnimating()
    }
    self.tableView.isUserInteractionEnabled = !self.isSavingRoute
  }

  private func showSaveError() {
    let alert = UIAlertController(
      title: String(localized: "경로를 저장하지 못했어요"),
      message: String(localized: "안내 시작을 눌러 다시 시도해 주세요."),
      preferredStyle: .alert
    )
    alert.addAction(UIAlertAction(title: String(localized: "확인"), style: .default))
    self.present(alert, animated: true)
  }

  // MARK: - Navigation

  override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
    super.prepare(for: segue, sender: sender)
    guard segue.identifier == Self.routeGuidanceSegue,
          let plan = sender as? RoutePlan,
          let guidance = segue.destination as? RouteGuidanceViewController
    else {
      return
    }

    guidance.configure(
      with: RouteGuidanceRequest(
        transportMode: plan.transportMode,
        stops: plan.stops,
        origin: self.origin
      )
    )
    guidance.hidesBottomBarWhenPushed = true
    guidance.modalPresentationStyle = .fullScreen
  }

  @IBAction private func backButtonDidTap() {
    if let navigation = self.navigationController,
       navigation.viewControllers.first !== self {
      navigation.popViewController(animated: true)
    } else if self.presentingViewController != nil {
      self.dismiss(animated: true)
    } else if let main = UIStoryboard(name: "Main", bundle: nil)
      .instantiateInitialViewController() {
      RootFadeSegue(identifier: nil, source: self, destination: main).perform()
    }
  }

  // MARK: - Stop Order

  @discardableResult
  private func moveStop(from source: IndexPath, to destination: IndexPath) -> Bool {
    guard !self.isSavingRoute,
          source != destination,
          self.stops.indices.contains(source.row),
          self.stops.indices.contains(destination.row)
    else {
      return false
    }

    let stop = self.stops.remove(at: source.row)
    self.stops.insert(stop, at: destination.row)
    self.tableView.performBatchUpdates {
      self.tableView.moveRow(at: source, to: destination)
    } completion: { [weak self] _ in
      self?.updateVisibleStopNumbers()
    }
    self.isSortedByDistance = false
    self.header.updateOrderHint(isEmpty: false, canReorder: true, isSortedByDistance: false)
    self.view.setNeedsLayout()
    return true
  }

  private func updateVisibleStopNumbers() {
    for case let cell as RouteSetupStopCell in self.tableView.visibleCells {
      if let indexPath = self.tableView.indexPath(for: cell) {
        self.configure(cell, at: indexPath)
      }
    }
  }

  private func configure(_ cell: RouteSetupStopCell, at indexPath: IndexPath) {
    let stop = self.stops[indexPath.row]
    let category = stop.categoryName ?? stop.place.category.displayName
    let distance = stop.distance.map {
      ($0 / 1_000).formatted(.number.precision(.fractionLength(1))) + "km"
    }
    cell.configure(
      number: indexPath.row + 1,
      name: stop.place.name,
      detail: [category, distance].compactMap { $0 }.joined(separator: " · "),
      isDragging: stop.place.id == self.draggedPlaceID
    )

    cell.accessibilityCustomActions = [-1, 1].compactMap { offset in
      guard self.stops.indices.contains(indexPath.row + offset) else { return nil }
      let title = offset < 0 ? "방문 순서 앞으로 이동" : "방문 순서 뒤로 이동"
      return UIAccessibilityCustomAction(name: title) { [weak self] _ in
        guard let self,
              !self.tableView.hasActiveDrag,
              let row = self.stops.firstIndex(where: { $0.place.id == stop.place.id })
        else {
          return false
        }
        return self.moveStop(
          from: IndexPath(row: row, section: 0),
          to: IndexPath(row: row + offset, section: 0)
        )
      }
    }
  }

  /// 임시 페이지 접근 화면에서 직접 열면 Figma의 예시 장소를 보여 준다.
  private func showSampleStops() {
    let samples: [(String, PlaceCategory, String, Double, Double, Double)] = [
      ("카페 하라케케", .cafe, "카페", 33.47, 126.33, 400),
      ("본연 흑돼지 본점", .restaurant, "식당", 33.48, 126.34, 1_100),
      ("오름", .nature, "자연/힐링", 33.49, 126.35, 2_800),
    ]
    self.stops = samples.enumerated().map { index, sample in
      let (name, category, categoryName, latitude, longitude, distance) = sample
      let place = Place(
        id: "route-setup-sample-\(index)",
        name: name,
        category: category,
        coordinate: Coordinate(latitude: latitude, longitude: longitude)
      )
      return Stop(place: place, distance: distance, categoryName: categoryName)
    }
    self.isSortedByDistance = true
  }
}

// MARK: - UITableViewDataSource

extension RouteSetupViewController: UITableViewDataSource {
  func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
    self.stops.count
  }

  func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    let cell = tableView.dequeueReusableCell(withIdentifier: RouteSetupStopCell.id, for: indexPath)
    if let stopCell = cell as? RouteSetupStopCell {
      self.configure(stopCell, at: indexPath)
    }
    return cell
  }
}

// MARK: - UITableViewDragDelegate, UITableViewDropDelegate

extension RouteSetupViewController: UITableViewDragDelegate, UITableViewDropDelegate {
  func tableView(
    _ tableView: UITableView,
    itemsForBeginning session: any UIDragSession,
    at indexPath: IndexPath
  ) -> [UIDragItem] {
    guard self.stops.count > 1,
          let cell = tableView.cellForRow(at: indexPath) as? RouteSetupStopCell,
          cell.isHandleHit(at: session.location(in: cell))
    else {
      return []
    }

    let id = self.stops[indexPath.row].place.id
    self.draggedPlaceID = id
    self.configure(cell, at: indexPath)
    session.localContext = tableView
    return [UIDragItem(itemProvider: NSItemProvider(object: id as NSString))]
  }

  func tableView(
    _ tableView: UITableView,
    dragSessionIsRestrictedToDraggingApplication session: any UIDragSession
  ) -> Bool {
    true
  }

  func tableView(
    _ tableView: UITableView,
    dragPreviewParametersForRowAt indexPath: IndexPath
  ) -> UIDragPreviewParameters? {
    (tableView.cellForRow(at: indexPath) as? RouteSetupStopCell)?.dragPreviewParameters()
  }

  func tableView(_ tableView: UITableView, dragSessionDidEnd session: any UIDragSession) {
    self.draggedPlaceID = nil
    self.updateVisibleStopNumbers()
  }

  func tableView(
    _ tableView: UITableView,
    dropSessionDidUpdate session: any UIDropSession,
    withDestinationIndexPath destinationIndexPath: IndexPath?
  ) -> UITableViewDropProposal {
    guard session.localDragSession?.localContext as? UITableView === tableView,
          let destinationIndexPath,
          self.stops.indices.contains(destinationIndexPath.row)
    else {
      return UITableViewDropProposal(operation: .forbidden)
    }
    return UITableViewDropProposal(operation: .move, intent: .insertAtDestinationIndexPath)
  }

  func tableView(
    _ tableView: UITableView,
    performDropWith coordinator: any UITableViewDropCoordinator
  ) {
    guard let item = coordinator.items.first,
          let source = item.sourceIndexPath,
          let destination = coordinator.destinationIndexPath,
          self.moveStop(from: source, to: destination)
    else {
      return
    }
    coordinator.drop(item.dragItem, toRowAt: destination)
  }
}

