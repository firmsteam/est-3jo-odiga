import MapKit
import UIKit

final class RouteGuidanceViewController: UIViewController {

  @IBOutlet weak var mapView: MKMapView!
  @IBOutlet private weak var bottomSheetContainer: UIView!
  @IBOutlet private weak var panelHeightConstraint: NSLayoutConstraint!

  var guidanceContent: RouteGuidanceContent? {
    didSet {
      if self.guidanceContent != nil, self.isViewLoaded {
        self.clearTestDrivingRoute()
      }
      self.renderBottomSheet()
    }
  }

  private enum TestDrive {
    static let origin = Coordinate(latitude: 33.5113, longitude: 126.4932)
    static let destination = Place(
      id: "driving-test-destination",
      name: "도착",
      category: .culture,
      coordinate: Coordinate(latitude: 33.4996, longitude: 126.5312)
    )
  }

  private enum MapControlLayout {
    static let size: CGFloat = 44
    static let horizontalInset: CGFloat = 16
    static let verticalSpacing: CGFloat = 12
  }

  private let locationService = PlanningLocationService()
  private let drivingRouteService = MapKitDrivingRouteService()
  private lazy var userTrackingButton = MKUserTrackingButton(mapView: self.mapView)
  private let routeOverviewButton = UIButton(type: .system)
  private weak var bottomSheet: RouteBottomSheetViewController?
  private var collapsedPanelHeight: CGFloat = 0
  private var routeTask: Task<Void, Never>?
  private var drivingOverlay: MKPolyline?
  private var testEndpoints: [MKPointAnnotation] = []
  private var drivingContent: RouteGuidanceContent?
  private var drivingStatus: String?

  private lazy var previewContent: RouteGuidanceContent? = {
    #if DEBUG
    return UserDefaults.standard.string(forKey: "RouteGuidancePreviewMode")
      .flatMap(TransportMode.init(rawValue:))
      .flatMap { $0 == .automobile ? nil : .preview(for: $0) }
    #else
    return nil
    #endif
  }()

  private var panelHeightRange: ClosedRange<CGFloat> {
    let safeAreaHeight = self.view.safeAreaLayoutGuide.layoutFrame.height
    let expandedHeight = max(self.collapsedPanelHeight, safeAreaHeight)
    let minimumHeight = self.bottomSheet?.minimumSheetHeight ?? 0
    let collapsedHeight = min(max(self.collapsedPanelHeight, minimumHeight), expandedHeight)
    return collapsedHeight...expandedHeight
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    self.collapsedPanelHeight = self.panelHeightConstraint.constant
    self.mapView.delegate = self
    self.mapView.showsCompass = false
    self.configureUserTrackingButton()
    self.configureRouteOverviewButton()
    self.locationService.onStateChange = { [weak self] state in
      self?.updateLocationVisibility(for: state)
    }
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    self.locationService.activate()
    self.loadTestDrivingRouteIfNeeded()
  }

  override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    self.locationService.deactivate()
    self.mapView.showsUserLocation = false
    self.updateMapControlsVisibility()
    self.cancelDrivingRouteRequest()
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()

    let minimumHeight = self.panelHeightRange.lowerBound
    if self.panelHeightConstraint.constant < minimumHeight {
      self.panelHeightConstraint.constant = minimumHeight
    }
    self.updateMapControlsVisibility()
  }

  override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
    super.prepare(for: segue, sender: sender)

    guard let bottomSheet = segue.destination as? RouteBottomSheetViewController
    else {
      return
    }

    self.bottomSheet = bottomSheet
    bottomSheet.heightRange = { [weak self] in self?.panelHeightRange }
    bottomSheet.onHeightChange = { [weak self] height, animated in
      self?.setPanelHeight(height, animated: animated)
    }
    bottomSheet.onEndGuidance = { [weak self] in self?.endGuidance() }

    self.renderBottomSheet()
  }

  // MARK: - Map Controls

  private func configureUserTrackingButton() {
    self.mapView.showsUserTrackingButton = false

    let button = self.userTrackingButton
    button.translatesAutoresizingMaskIntoConstraints = false
    button.isHidden = true
    self.view.insertSubview(button, belowSubview: self.bottomSheetContainer)

    NSLayoutConstraint.activate([
      button.leadingAnchor.constraint(
        equalTo: self.view.safeAreaLayoutGuide.leadingAnchor,
        constant: MapControlLayout.horizontalInset
      ),
      button.bottomAnchor.constraint(
        equalTo: self.bottomSheetContainer.topAnchor,
        constant: -MapControlLayout.verticalSpacing
      ),
      button.widthAnchor.constraint(equalToConstant: MapControlLayout.size),
      button.heightAnchor.constraint(equalToConstant: MapControlLayout.size)
    ])
  }

  private func configureRouteOverviewButton() {
    let button = self.routeOverviewButton
    var configuration = UIButton.Configuration.filled()
    configuration.image = UIImage(systemName: "point.bottomleft.filled.forward.to.point.topright.scurvepath")
    configuration.baseBackgroundColor = UIColor(named: "backgroundSurface") ?? .systemBackground
    configuration.baseForegroundColor = UIColor(named: "iconPrimary") ?? .label
    configuration.cornerStyle = .capsule
    configuration.contentInsets = .zero
    button.configuration = configuration
    button.accessibilityLabel = "전체 경로 보기"
    button.translatesAutoresizingMaskIntoConstraints = false
    button.isHidden = true
    button.addTarget(self, action: #selector(self.routeOverviewButtonDidTap), for: .touchUpInside)
    self.view.insertSubview(button, belowSubview: self.bottomSheetContainer)

    NSLayoutConstraint.activate([
      button.topAnchor.constraint(
        equalTo: self.view.safeAreaLayoutGuide.topAnchor,
        constant: MapControlLayout.verticalSpacing
      ),
      button.trailingAnchor.constraint(
        equalTo: self.view.safeAreaLayoutGuide.trailingAnchor,
        constant: -MapControlLayout.horizontalInset
      ),
      button.widthAnchor.constraint(equalToConstant: MapControlLayout.size),
      button.heightAnchor.constraint(equalToConstant: MapControlLayout.size)
    ])
  }

  private func updateMapControlsVisibility() {
    let mapHeight = self.bottomSheetContainer.frame.minY
      - self.view.safeAreaLayoutGuide.layoutFrame.minY
    let hasRoomForButton = mapHeight >= MapControlLayout.size + MapControlLayout.verticalSpacing
    self.userTrackingButton.isHidden = !self.mapView.showsUserLocation || !hasRoomForButton
    self.routeOverviewButton.isHidden = self.drivingOverlay == nil || !hasRoomForButton
  }

  @objc private func routeOverviewButtonDidTap() {
    guard let overlay = self.drivingOverlay else { return }

    self.mapView.setUserTrackingMode(.none, animated: false)
    self.fitMap(to: overlay.boundingMapRect, animated: true)
  }

  private func updateLocationVisibility(for state: PlanningLocationService.State) {
    switch state {
    case .locating, .available:
      self.mapView.showsUserLocation = true
    case .awaitingAuthorization, .denied:
      self.mapView.showsUserLocation = false
    case .failed:
      break
    }
    self.updateMapControlsVisibility()
  }

  // MARK: - Driving Route

  private func loadTestDrivingRouteIfNeeded() {
    guard self.guidanceContent == nil,
          self.previewContent == nil,
          self.routeTask == nil,
          self.drivingOverlay == nil
    else {
      return
    }

    self.showTestEndpoints()
    self.updateDrivingContent(segment: nil, statusMessage: "경로를 찾는 중입니다.")

    self.routeTask = Task { [weak self, service = self.drivingRouteService] in
      do {
        let segment = try await service.route(
          from: TestDrive.origin,
          to: TestDrive.destination.coordinate
        )
        guard !Task.isCancelled, let self else { return }
        self.routeTask = nil
        guard self.guidanceContent == nil else { return }

        if let segment {
          self.showDrivingRoute(segment)
          self.updateDrivingContent(segment: segment, statusMessage: nil)
        } else {
          self.updateDrivingContent(
            segment: nil,
            statusMessage: "자동차 경로가 없습니다."
          )
        }
      } catch {
        guard !Task.isCancelled, let self else { return }
        self.routeTask = nil
        guard self.guidanceContent == nil else { return }

        let message = (error as? MKError)?.code == .directionsNotFound
          ? "자동차 경로가 없습니다."
          : "경로를 불러오지 못했습니다."
        self.updateDrivingContent(segment: nil, statusMessage: message)
      }
    }
  }

  private func updateDrivingContent(segment: RouteSegment?, statusMessage: String?) {
    self.drivingStatus = statusMessage
    let leg = RouteGuidanceContent.Leg(
      destination: TestDrive.destination,
      segment: segment,
      showsPlaceDetails: false
    )
    self.drivingContent = RouteGuidanceContent(
      transportMode: .automobile,
      arrivalDate: segment.map { Date().addingTimeInterval($0.expectedTravelTime) },
      legs: [leg],
      originName: "출발"
    )
    self.renderBottomSheet()
  }

  private func renderBottomSheet() {
    if let content = self.guidanceContent ?? self.previewContent {
      self.bottomSheet?.render(content)
    } else {
      self.bottomSheet?.render(self.drivingContent, statusMessage: self.drivingStatus)
    }
  }

  private func showTestEndpoints() {
    guard self.testEndpoints.isEmpty else { return }

    let departure = MKPointAnnotation()
    departure.title = "출발"
    departure.coordinate = self.mapCoordinate(for: TestDrive.origin)

    let destination = MKPointAnnotation()
    destination.title = TestDrive.destination.name
    destination.coordinate = self.mapCoordinate(for: TestDrive.destination.coordinate)

    self.testEndpoints = [departure, destination]
    self.mapView.addAnnotations(self.testEndpoints)

    let departurePoint = MKMapPoint(departure.coordinate)
    let destinationPoint = MKMapPoint(destination.coordinate)
    let departureRect = MKMapRect(origin: departurePoint, size: MKMapSize(width: 1, height: 1))
    let destinationRect = MKMapRect(origin: destinationPoint, size: MKMapSize(width: 1, height: 1))
    self.fitMap(to: departureRect.union(destinationRect), animated: false)
  }

  private func showDrivingRoute(_ segment: RouteSegment) {
    let coordinates = segment.polyline.map(self.mapCoordinate(for:))
    let overlay = MKPolyline(coordinates: coordinates, count: coordinates.count)
    self.drivingOverlay = overlay
    self.mapView.addOverlay(overlay, level: .aboveRoads)
    self.updateMapControlsVisibility()
    self.fitMap(to: overlay.boundingMapRect, animated: true)
  }

  private func fitMap(to rect: MKMapRect, animated: Bool) {
    let mapBounds = self.mapView.bounds
    let sheetTop = self.bottomSheetContainer.convert(CGPoint.zero, to: self.mapView).y
    let top = self.view.safeAreaInsets.top + 24
    let bottom = min(mapBounds.maxY - sheetTop + 24, max(0, mapBounds.height - top - 24))
    let padding = UIEdgeInsets(
      top: top,
      left: 32,
      bottom: bottom,
      right: MapControlLayout.horizontalInset + MapControlLayout.size + 8
    )
    self.mapView.setVisibleMapRect(rect, edgePadding: padding, animated: animated)
  }

  private func cancelDrivingRouteRequest() {
    self.routeTask?.cancel()
    self.routeTask = nil
    self.drivingRouteService.cancel()
  }

  private func clearTestDrivingRoute() {
    self.cancelDrivingRouteRequest()
    self.mapView.removeAnnotations(self.testEndpoints)
    self.testEndpoints = []
    if let overlay = self.drivingOverlay {
      self.mapView.removeOverlay(overlay)
      self.drivingOverlay = nil
    }
    self.drivingContent = nil
    self.drivingStatus = nil
    self.updateMapControlsVisibility()
  }

  private func mapCoordinate(for coordinate: Coordinate) -> CLLocationCoordinate2D {
    CLLocationCoordinate2D(latitude: coordinate.latitude, longitude: coordinate.longitude)
  }

  // MARK: - Bottom Sheet

  private func setPanelHeight(_ height: CGFloat, animated: Bool) {
    self.view.layoutIfNeeded()
    self.panelHeightConstraint.constant = height

    if animated {
      UIView.animate(withDuration: 0.25) {
        self.view.layoutIfNeeded()
      }
    } else {
      self.view.layoutIfNeeded()
    }
  }

  private func endGuidance() {
    if let tabBarController = self.tabBarController, self.selectHome(in: tabBarController) {
      return
    }

    guard let homeTabs = UIStoryboard(name: "Main", bundle: nil).instantiateInitialViewController()
            as? UITabBarController,
          self.selectHome(in: homeTabs)
    else {
      return
    }

    RootFadeSegue(identifier: nil, source: self, destination: homeTabs).perform()
  }

  private func selectHome(in tabBarController: UITabBarController) -> Bool {
    for controller in tabBarController.viewControllers ?? [] {
      if controller is HomeViewController {
        tabBarController.selectedViewController = controller
        return true
      }
      if let navigation = controller as? UINavigationController,
         navigation.viewControllers.first is HomeViewController {
        navigation.popToRootViewController(animated: false)
        tabBarController.selectedViewController = navigation
        return true
      }
    }
    return false
  }
}

// MARK: - MKMapViewDelegate

extension RouteGuidanceViewController: MKMapViewDelegate {
  func mapView(_ mapView: MKMapView, rendererFor overlay: any MKOverlay) -> MKOverlayRenderer {
    guard let route = overlay as? MKPolyline else { return MKOverlayRenderer(overlay: overlay) }

    let renderer = MKPolylineRenderer(polyline: route)
    renderer.strokeColor = UIColor(named: "transportCar") ?? .systemBlue
    renderer.lineWidth = 7
    renderer.lineCap = .round
    renderer.lineJoin = .round
    return renderer
  }

  func mapView(_ mapView: MKMapView, viewFor annotation: any MKAnnotation) -> MKAnnotationView? {
    guard let point = annotation as? MKPointAnnotation else { return nil }

    let identifier = "RouteEndpoint"
    let marker = mapView.dequeueReusableAnnotationView(withIdentifier: identifier)
      as? MKMarkerAnnotationView
      ?? MKMarkerAnnotationView(annotation: point, reuseIdentifier: identifier)
    let isDeparture = point === self.testEndpoints.first
    marker.annotation = point
    marker.markerTintColor = isDeparture ? .systemGreen : .systemRed
    marker.glyphImage = UIImage(systemName: isDeparture ? "location.fill" : "flag.fill")
    marker.titleVisibility = .visible
    return marker
  }
}

