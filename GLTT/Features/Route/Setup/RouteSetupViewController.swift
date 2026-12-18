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
  @IBOutlet private weak var startButton: UIButton!

  private struct Stop {
    let place: Place
    let distance: Double?
    var categoryName: String? = nil
  }

  private let tableView = UITableView()
  private let header = RouteSetupHeader()
  private var stops: [Stop] = []
  private var mode: TransportMode = .walking
  private var isConfigured = false
  private var isSortedByDistance = false
  private var draggedPlaceID: String?

  // MARK: - Configuration

  /// 새 일정의 방문지를 출발 위치에서 가까운 순으로 표시한다.
  func configure(places: [Place], origin: Coordinate?) {
    self.isConfigured = true
    self.mode = .walking

    let start = origin.flatMap(Self.location(for:))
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
    configuration.image = UIImage(named: "SearchFiltersBack")?.withRenderingMode(.alwaysTemplate)
    configuration.baseForegroundColor = UIColor(named: "iconPrimary")
    configuration.cornerStyle = .capsule
    configuration.contentInsets = .zero
    let backButton = UIButton(configuration: configuration)
    backButton.accessibilityLabel = "뒤로 가기"
    backButton.translatesAutoresizingMaskIntoConstraints = false
    backButton.addTarget(self, action: #selector(self.backButtonDidTap), for: .touchUpInside)
    self.view.addSubview(backButton)
    let navigationLeading = self.setupNavigationBar.leadingAnchor
    NSLayoutConstraint.activate([
      backButton.widthAnchor.constraint(equalToConstant: 44),
      backButton.heightAnchor.constraint(equalToConstant: 44),
      backButton.leadingAnchor.constraint(equalTo: navigationLeading, constant: 20),
      backButton.centerYAnchor.constraint(equalTo: self.setupNavigationBar.centerYAnchor),
    ])
  }

  private func configureStartButton() {
    var configuration = UIButton.Configuration.prominentGlass()
    configuration.buttonSize = .large
    configuration.cornerStyle = .capsule
    configuration.baseBackgroundColor = UIColor(named: "brandPrimary")
    configuration.baseForegroundColor = UIColor(named: "textOnBrand")
    configuration.title = "안내 시작"
    configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer {
      attributes in
      var attributes = attributes
      attributes.font = RouteSetupTypography.font("Bold", size: 16, style: .body)
      return attributes
    }
    self.startButton.configuration = configuration
  }

  private func configureTableView() {
    self.tableView.backgroundColor = .clear
    self.tableView.separatorStyle = .none
    self.tableView.rowHeight = UITableView.automaticDimension
    self.tableView.estimatedRowHeight = 78
    self.tableView.allowsSelection = false
    self.tableView.contentInsetAdjustmentBehavior = .never
    self.tableView.dataSource = self
    self.tableView.dragDelegate = self
    self.tableView.dropDelegate = self
    self.tableView.dragInteractionEnabled = true
    self.tableView.register(
      RouteSetupStopCell.self,
      forCellReuseIdentifier: RouteSetupStopCell.id
    )
    self.header.onSelectMode = { [weak self] mode in
      self?.mode = mode
      self?.header.selectMode(mode)
    }

    self.tableView.translatesAutoresizingMaskIntoConstraints = false
    self.view.insertSubview(self.tableView, belowSubview: self.setupNavigationBar)
    let safeArea = self.view.safeAreaLayoutGuide
    NSLayoutConstraint.activate([
      self.tableView.topAnchor.constraint(equalTo: self.setupNavigationBar.bottomAnchor),
      self.tableView.leadingAnchor.constraint(equalTo: safeArea.leadingAnchor),
      self.tableView.trailingAnchor.constraint(equalTo: safeArea.trailingAnchor),
      self.tableView.bottomAnchor.constraint(equalTo: self.startButton.topAnchor, constant: -12),
    ])
  }

  private func refresh() {
    self.header.selectMode(self.mode)
    self.header.updateOrderHint(
      isEmpty: self.stops.isEmpty,
      canReorder: self.stops.count > 1,
      isSortedByDistance: self.isSortedByDistance
    )
    self.tableView.reloadData()
    self.startButton.isEnabled = !self.stops.isEmpty
    self.view.setNeedsLayout()
  }

  // MARK: - Navigation

  @objc private func backButtonDidTap() {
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
    guard source != destination,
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

