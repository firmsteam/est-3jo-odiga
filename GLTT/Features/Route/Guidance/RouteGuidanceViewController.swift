import CoreLocation
import MapKit
import UIKit

final class RouteGuidanceViewController: UIViewController {

  @IBOutlet weak var mapView: MKMapView!
  @IBOutlet private weak var bottomSheetContainer: UIView!
  @IBOutlet private weak var panelHeightConstraint: NSLayoutConstraint!

  private final class RoutePoint: MKPointAnnotation {
    let stopNumber: Int?

    init(_ coordinate: Coordinate, title: String, stopNumber: Int? = nil) {
      self.stopNumber = stopNumber
      super.init()
      self.coordinate = CLLocationCoordinate2D(
        latitude: coordinate.latitude,
        longitude: coordinate.longitude
      )
      self.title = title
    }
  }

  private struct LegLookup {
    let segment: RouteSegment?
    var message: String? = nil
  }

  private struct RouteLine {
    let stopNumber: Int
    let isDashed: Bool
  }

  private enum MapControlLayout {
    static let size: CGFloat = 44
    static let horizontalInset: CGFloat = 16
    static let verticalSpacing: CGFloat = 12
    static let userTrackingRadius: CLLocationDistance = 100
  }

  private let locationService = PlanningLocationService()
  private let mapKitRouteService = MapKitRouteService()
  private lazy var kakaoTransitService = KakaoTransitService()
  private let userTrackingButton = UIButton(type: .system)
  private let userTrackingGlassView = UIVisualEffectView()
  private let routeOverviewButton = UIButton(type: .system)

  #if DEBUG
  private let debugRoutePlaybackButton = UIButton(type: .system)
  private let debugLocationAnnotation = MKPointAnnotation()
  private var debugRoutePlaybackTask: Task<Void, Never>?
  private var debugLocation: CLLocation?
  private var showedUserLocationBeforePlayback = false
  #endif

  private weak var bottomSheet: RouteBottomSheetViewController?
  private var collapsedPanelHeight: CGFloat = 0

  private var request: RouteGuidanceRequest?
  private var routeContent: RouteGuidanceContent?
  private var routeStatus: String?
  private var routeTask: Task<Void, Never>?
  private var isGuidanceVisible = false
  private var didFinishRouteLoad = false
  private var isFollowingUserLocation = false
  private var lastFollowedCoordinate: Coordinate?
  private var lastArrivalTimestamp = Date.distantPast

  private var routeOrigin: Coordinate?
  private var routePoints: [RoutePoint] = []
  private var routeOverlays: [MKPolyline: RouteLine] = [:]

  private static let arrivalRadius: CLLocationDistance = 50
  private static let maximumArrivalLocationAge: TimeInterval = 30

  private var nextStopIndex: Int { self.routeContent?.nextStopIndex ?? 0 }
  private var nextStopNumber: Int { self.nextStopIndex + 1 }

  private var panelHeightRange: ClosedRange<CGFloat> {
    let safeAreaHeight = self.view.safeAreaLayoutGuide.layoutFrame.height
    let expandedHeight = max(self.collapsedPanelHeight, safeAreaHeight)
    let minimumHeight = self.bottomSheet?.minimumSheetHeight ?? 0
    let collapsedHeight = min(max(self.collapsedPanelHeight, minimumHeight), expandedHeight)
    return collapsedHeight...expandedHeight
  }

  /// 경로 설정에서 확정한 이동 수단과 방문 순서로 경로를 조회한다.
  func configure(with request: RouteGuidanceRequest) {
    self.request = request
    guard self.isViewLoaded else { return }

    self.resetRoute()
    if self.isGuidanceVisible {
      self.showRouteOverview(animated: false)
      self.locationService.refresh()
    }
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    self.collapsedPanelHeight = self.panelHeightConstraint.constant
    self.mapView.register(
      RouteStopAnnotationView.self,
      forAnnotationViewWithReuseIdentifier: RouteStopAnnotationView.reuseIdentifier
    )
    self.mapView.delegate = self
    self.mapView.showsCompass = false
    self.configureUserTrackingButton()
    self.configureRouteOverviewButton()
    #if DEBUG
    self.configureDebugRoutePlaybackButton()
    #endif
    self.configureBottomSheetBackground()
    self.locationService.onStateChange = { [weak self] state in
      self?.locationDidChange(state)
    }
    self.resetRoute()
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    self.isGuidanceVisible = true
    if !self.didFinishRouteLoad {
      self.showRouteOverview(animated: false)
    }
    self.locationService.activate()
  }

  override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    self.isGuidanceVisible = false
    #if DEBUG
    self.stopDebugRoutePlayback(restoreLocation: false)
    #endif
    self.setUserTracking(false)
    self.locationService.deactivate()
    self.mapView.showsUserLocation = false
    self.updateMapControlsVisibility()
    self.cancelRouteRequest()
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
    bottomSheet.onEndGuidance = { [weak self] in self?.confirmEndGuidance() }

    self.renderBottomSheet()
  }

  private func configureBottomSheetBackground() {
    let effect = UIGlassEffect(style: .regular)
    let surfaceColor = UIColor(named: "backgroundSurface") ?? .systemBackground
    effect.tintColor = UIColor { traits in
      let opacity: CGFloat = traits.userInterfaceStyle == .dark ? 0.7 : 0.35
      return surfaceColor.resolvedColor(with: traits).withAlphaComponent(opacity)
    }

    let glassView = UIVisualEffectView(effect: effect)
    glassView.cornerConfiguration = RouteBottomSheetViewController.sheetCorners
    glassView.isUserInteractionEnabled = false
    glassView.translatesAutoresizingMaskIntoConstraints = false
    self.view.insertSubview(glassView, belowSubview: self.bottomSheetContainer)

    NSLayoutConstraint.activate([
      glassView.topAnchor.constraint(equalTo: self.bottomSheetContainer.topAnchor),
      glassView.leadingAnchor.constraint(equalTo: self.bottomSheetContainer.leadingAnchor),
      glassView.trailingAnchor.constraint(equalTo: self.bottomSheetContainer.trailingAnchor),
      glassView.bottomAnchor.constraint(equalTo: self.bottomSheetContainer.bottomAnchor),
    ])
  }

  // MARK: - Map Controls

  private func configureUserTrackingButton() {
    self.mapView.showsUserTrackingButton = false
    let mapPan = UIPanGestureRecognizer(target: self, action: #selector(self.mapDidPan(_:)))
    mapPan.maximumNumberOfTouches = 1
    mapPan.cancelsTouchesInView = false
    mapPan.delegate = self
    self.mapView.addGestureRecognizer(mapPan)

    let effect = UIGlassEffect(style: .regular)
    effect.isInteractive = true
    let glassView = self.userTrackingGlassView
    glassView.effect = effect
    glassView.cornerConfiguration = .capsule()
    glassView.translatesAutoresizingMaskIntoConstraints = false
    glassView.isHidden = true
    self.view.insertSubview(glassView, belowSubview: self.bottomSheetContainer)

    let button = self.userTrackingButton
    button.tintColor = UIColor(named: "iconPrimary") ?? .label
    button.accessibilityLabel = "현재 위치"
    button.addTarget(self, action: #selector(self.userTrackingButtonDidTap), for: .touchUpInside)
    self.updateUserTrackingButton()
    button.translatesAutoresizingMaskIntoConstraints = false
    let contentView = glassView.contentView
    contentView.addSubview(button)

    NSLayoutConstraint.activate([
      glassView.leadingAnchor.constraint(
        equalTo: self.view.safeAreaLayoutGuide.leadingAnchor,
        constant: MapControlLayout.horizontalInset
      ),
      glassView.bottomAnchor.constraint(
        equalTo: self.bottomSheetContainer.topAnchor,
        constant: -MapControlLayout.verticalSpacing
      ),
      glassView.widthAnchor.constraint(equalToConstant: MapControlLayout.size),
      glassView.heightAnchor.constraint(equalToConstant: MapControlLayout.size),
      button.topAnchor.constraint(equalTo: contentView.topAnchor),
      button.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
      button.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
      button.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
    ])
  }

  private func updateUserTrackingButton() {
    let isFollowing = self.isFollowingUserLocation
    let symbolName = isFollowing ? "location.fill" : "location"
    self.userTrackingButton.setImage(UIImage(systemName: symbolName), for: .normal)
    self.userTrackingButton.accessibilityValue = isFollowing ? "추적 중" : "추적 꺼짐"
  }

  @objc private func userTrackingButtonDidTap() {
    self.setUserTracking(!self.isFollowingUserLocation)
  }

  @objc private func mapDidPan(_ gesture: UIPanGestureRecognizer) {
    if gesture.state == .began && self.isFollowingUserLocation {
      self.setUserTracking(false)
    }
  }

  private func setUserTracking(_ enabled: Bool) {
    self.isFollowingUserLocation = enabled
    self.lastFollowedCoordinate = nil
    self.updateUserTrackingButton()
    if enabled {
      #if DEBUG
      if self.debugRoutePlaybackTask != nil {
        self.followUserLocation(self.debugLocation)
        return
      }
      #endif
      self.followUserLocation(self.mapView.userLocation.location)
    }
  }

  private func followUserLocation(_ location: CLLocation?) {
    guard self.isFollowingUserLocation,
          let location,
          location.horizontalAccuracy >= 0,
          CLLocationCoordinate2DIsValid(location.coordinate)
    else {
      return
    }

    let coordinate = location.coordinate
    let current = Coordinate(latitude: coordinate.latitude, longitude: coordinate.longitude)
    let previous = self.lastFollowedCoordinate
    guard current != previous else { return }
    self.lastFollowedCoordinate = current

    if previous != nil {
      self.mapView.setCenter(coordinate, animated: true)
      return
    }

    let diameter = MapControlLayout.userTrackingRadius * 2
    let region = MKCoordinateRegion(
      center: coordinate,
      latitudinalMeters: diameter,
      longitudinalMeters: diameter
    )
    self.mapView.setRegion(region, animated: true)
  }

  private func configureRouteOverviewButton() {
    let button = self.routeOverviewButton
    var configuration = UIButton.Configuration.glass()
    configuration.image = UIImage(systemName: "point.topleft.down.to.point.bottomright.filled.curvepath")?.withRenderingMode(.alwaysTemplate)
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
    #if DEBUG
    let showsTrackingButton = self.mapView.showsUserLocation || self.debugRoutePlaybackTask != nil
    self.updateDebugRoutePlaybackButton(hasRoom: hasRoomForButton)
    #else
    let showsTrackingButton = self.mapView.showsUserLocation
    #endif
    self.userTrackingGlassView.isHidden = !showsTrackingButton || !hasRoomForButton
    self.routeOverviewButton.isHidden = self.routeOverlays.isEmpty || !hasRoomForButton
  }

  @objc private func routeOverviewButtonDidTap() {
    self.setUserTracking(false)
    self.showRouteOverview(animated: true)
  }

  // MARK: - Route Loading

  private func locationDidChange(_ state: PlanningLocationService.State) {
    #if DEBUG
    guard self.debugRoutePlaybackTask == nil else { return }
    #endif
    switch state {
    case .locating, .available:
      self.mapView.showsUserLocation = true
    case .awaitingAuthorization, .denied:
      self.setUserTracking(false)
      self.mapView.showsUserLocation = false
    case .failed:
      break
    }
    self.updateMapControlsVisibility()

    guard self.isGuidanceVisible,
          let request = self.request,
          self.routeContent?.nextLeg != nil,
          self.routeTask == nil,
          !self.didFinishRouteLoad
    else {
      return
    }

    switch state {
    case .available(let coordinate):
      if let location = self.mapView.userLocation.location,
         self.advanceRouteIfArrived(at: location) {
        return
      }
      self.loadRoute(from: coordinate, originName: "시작 위치", showOriginPin: false)
    case .denied, .failed:
      if let origin = request.origin {
        self.loadRoute(from: origin, originName: "출발 위치", showOriginPin: true)
      } else {
        self.routeStatus = "출발 위치를 확인할 수 없습니다."
        self.renderBottomSheet()
      }
    case .awaitingAuthorization, .locating:
      self.routeStatus = "출발 위치를 확인하는 중입니다."
      self.renderBottomSheet()
    }
  }

  private func resetRoute() {
    #if DEBUG
    self.stopDebugRoutePlayback(restoreLocation: false)
    #endif
    self.cancelRouteRequest()
    self.clearRouteOverlays()
    self.lastArrivalTimestamp = .distantPast
    self.routeOrigin = nil
    self.didFinishRouteLoad = false
    self.routeStatus = nil

    self.routeContent = self.request.map { request in
      RouteGuidanceContent(
        transportMode: request.transportMode,
        arrivalDate: nil,
        legs: request.stops.map { RouteGuidanceContent.Leg(destination: $0, segment: nil) }
      )
    }
    self.showRoutePoints(stops: self.request?.stops ?? [])
    self.renderBottomSheet()
  }

  private func loadRoute(from origin: Coordinate, originName: String, showOriginPin: Bool) {
    guard let request = self.request,
          var content = self.routeContent,
          content.nextLeg != nil,
          self.routeTask == nil,
          !self.didFinishRouteLoad
    else {
      return
    }

    content.arrivalDate = nil
    if content.nextStopIndex == 0 {
      content.originName = originName
    }
    self.routeContent = content
    self.routeOrigin = origin
    self.clearRouteOverlays()
    self.showRoutePoints(stops: request.stops, origin: showOriginPin ? origin : nil)
    self.routeStatus = "경로를 찾는 중입니다."
    self.renderBottomSheet()

    self.routeTask = Task { [weak self, content] in
      var updatedContent = content
      var departure = origin
      var firstIssue: String?

      for index in content.legs.indices.dropFirst(content.nextStopIndex) {
        let stop = content.legs[index].destination
        guard !Task.isCancelled,
              let lookup = await self?.lookupSegment(
                from: departure,
                to: stop,
                mode: request.transportMode
              ),
              !Task.isCancelled,
              let self
        else {
          return
        }

        if let segment = lookup.segment {
          updatedContent.legs[index] = RouteGuidanceContent.Leg(destination: stop, segment: segment)
          if index == content.nextStopIndex {
            updatedContent.arrivalDate = Date().addingTimeInterval(segment.expectedTravelTime)
          }
          self.showSegment(segment, mode: request.transportMode, stopNumber: index + 1)
        }
        departure = stop.coordinate
        if firstIssue == nil {
          firstIssue = lookup.message
        }

        self.routeContent = updatedContent
        self.renderBottomSheet()
      }

      guard !Task.isCancelled, let self else { return }
      self.routeTask = nil
      self.didFinishRouteLoad = true
      self.routeStatus = firstIssue
      self.renderBottomSheet()
      if !self.isFollowingUserLocation {
        self.showRouteOverview(animated: true)
      }
    }
  }

  private func advanceRouteIfArrived(at location: CLLocation) -> Bool {
    guard let request = self.request,
          var content = self.routeContent,
          let destination = content.nextLeg?.destination.coordinate,
          CLLocationCoordinate2DIsValid(location.coordinate),
          (0...Self.arrivalRadius).contains(location.horizontalAccuracy),
          abs(location.timestamp.timeIntervalSinceNow) <= Self.maximumArrivalLocationAge,
          location.timestamp > self.lastArrivalTimestamp
    else {
      return false
    }

    let target = CLLocation(latitude: destination.latitude, longitude: destination.longitude)
    guard location.distance(from: target) <= Self.arrivalRadius else { return false }

    self.lastArrivalTimestamp = location.timestamp
    content.nextStopIndex += 1
    content.arrivalDate = nil
    self.routeContent = content
    self.cancelRouteRequest()
    self.didFinishRouteLoad = content.isComplete

    if content.isComplete {
      self.routeStatus = nil
      self.routeOrigin = nil
      self.clearRouteOverlays()
      self.showRoutePoints(stops: request.stops)
      self.renderBottomSheet()
    } else {
      let origin = Coordinate(
        latitude: location.coordinate.latitude,
        longitude: location.coordinate.longitude
      )
      self.loadRoute(from: origin, originName: "시작 위치", showOriginPin: false)
    }
    return true
  }

  private func lookupSegment(
    from origin: Coordinate,
    to stop: Place,
    mode: TransportMode
  ) async -> LegLookup {
    if origin == stop.coordinate {
      return LegLookup(segment: RouteSegment(
        distanceMeters: 0,
        expectedTravelTime: 0,
        polyline: [],
        steps: []
      ))
    }

    do {
      let segment: RouteSegment?
      switch mode {
      case .walking, .automobile:
        segment = try await self.mapKitRouteService.route(
          from: origin,
          to: stop.coordinate,
          mode: mode
        )
      case .bus:
        segment = try await self.kakaoTransitService.fetchBusRoutes(
          from: origin,
          to: stop.coordinate
        ).first
      }

      guard let segment else {
        return LegLookup(segment: nil, message: "\(stop.name)까지의 경로가 없습니다.")
      }
      let hasRouteLine = mode == .bus
        ? segment.steps.contains { $0.polyline.count > 1 }
        : segment.polyline.count > 1
      let message = !hasRouteLine
        ? "\(stop.name)까지의 경로선을 표시할 수 없습니다."
        : nil
      return LegLookup(segment: segment, message: message)
    } catch KakaoTransitServiceError.missingRESTAPIKey,
            HTTPClientError.unexpectedStatusCode(401),
            HTTPClientError.unexpectedStatusCode(403) {
      return LegLookup(segment: nil, message: "카카오맵 버스 경로 조회 설정을 확인해 주세요.")
    } catch {
      return LegLookup(segment: nil, message: "\(stop.name)까지의 경로를 불러오지 못했습니다.")
    }
  }

  private func cancelRouteRequest() {
    self.routeTask?.cancel()
    self.routeTask = nil
    self.mapKitRouteService.cancel()
  }

  private func renderBottomSheet() {
    self.bottomSheet?.render(self.routeContent, statusMessage: self.routeStatus)
  }

  // MARK: - Route Map

  private func showRoutePoints(stops: [Place], origin: Coordinate? = nil) {
    self.mapView.removeAnnotations(self.routePoints)
    self.routePoints = stops.dropFirst(self.nextStopIndex).enumerated().map { offset, place in
      RoutePoint(place.coordinate, title: place.name, stopNumber: self.nextStopNumber + offset)
    }
    if let origin {
      self.routePoints.append(RoutePoint(origin, title: "출발"))
    }
    self.mapView.addAnnotations(self.routePoints)
  }

  private func showSegment(_ segment: RouteSegment, mode: TransportMode, stopNumber: Int) {
    if mode == .bus {
      for step in segment.steps {
        self.showPolyline(
          step.polyline,
          stopNumber: stopNumber,
          isDashed: step.transportMode == .walking
        )
      }
    } else {
      self.showPolyline(segment.polyline, stopNumber: stopNumber)
    }
    self.updateMapControlsVisibility()
  }

  private func showPolyline(
    _ points: [Coordinate],
    stopNumber: Int,
    isDashed: Bool = false
  ) {
    guard points.count > 1 else { return }
    let coordinates = points.map {
      CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude)
    }
    let overlay = MKPolyline(coordinates: coordinates, count: coordinates.count)
    self.routeOverlays[overlay] = RouteLine(stopNumber: stopNumber, isDashed: isDashed)
    if stopNumber == self.nextStopNumber {
      self.mapView.addOverlay(overlay, level: .aboveRoads)
    } else {
      self.mapView.insertOverlay(overlay, at: 0, level: .aboveRoads)
    }
  }

  private func routeColor(for stopNumber: Int) -> UIColor {
    if stopNumber == self.nextStopNumber {
      return UIColor(named: "brandPrimary") ?? .systemOrange
    }
    return UIColor(named: "transportWalk") ?? .systemGray
  }

  private func clearRouteOverlays() {
    self.mapView.removeOverlays(Array(self.routeOverlays.keys))
    self.routeOverlays.removeAll()
    self.updateMapControlsVisibility()
  }

  private func showRouteOverview(animated: Bool) {
    var bounds = self.routeOverlays.keys.reduce(MKMapRect.null) {
      $0.union($1.boundingMapRect)
    }
    var coordinates = self.routePoints.map(\.coordinate)
    if let origin = self.routeOrigin {
      coordinates.append(
        CLLocationCoordinate2D(latitude: origin.latitude, longitude: origin.longitude)
      )
    }
    for coordinate in coordinates {
      let point = MKMapPoint(coordinate)
      bounds = bounds.union(MKMapRect(x: point.x, y: point.y, width: 1, height: 1))
    }
    guard !bounds.isNull else { return }

    let center = MKMapPoint(x: bounds.midX, y: bounds.midY)
    let minimumSpan = MKMapPointsPerMeterAtLatitude(center.coordinate.latitude) * 400
    let overviewBounds = bounds.insetBy(
      dx: -max(0, minimumSpan - bounds.width) / 2,
      dy: -max(0, minimumSpan - bounds.height) / 2
    )
    self.fitMap(to: overviewBounds, animated: animated)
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

  private func confirmEndGuidance() {
    guard self.presentedViewController == nil else { return }

    let alert = UIAlertController(
      title: String(localized: "안내를 종료할까요?"),
      message: nil,
      preferredStyle: .alert
    )
    alert.addAction(UIAlertAction(title: String(localized: "취소"), style: .cancel))
    let end = UIAlertAction(
      title: String(localized: "안내 종료"),
      style: .destructive
    ) { [weak self] _ in
      self?.endGuidance()
    }
    alert.addAction(end)
    self.present(alert, animated: true)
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
  func mapView(_ mapView: MKMapView, didUpdate userLocation: MKUserLocation) {
    #if DEBUG
    guard self.debugRoutePlaybackTask == nil else { return }
    #endif
    guard self.isGuidanceVisible,
          mapView.showsUserLocation,
          let location = userLocation.location,
          location.horizontalAccuracy >= 0
    else {
      return
    }
    self.followUserLocation(location)
    guard self.routeContent?.nextLeg != nil else { return }
    if self.advanceRouteIfArrived(at: location) { return }

    #if targetEnvironment(simulator)
    let coordinate = Coordinate(
      latitude: location.coordinate.latitude,
      longitude: location.coordinate.longitude
    )
    guard coordinate.isValid else { return }

    let hasOriginPin = self.routePoints.contains { $0.stopNumber == nil }
    guard self.routeOrigin != coordinate || hasOriginPin else { return }

    self.cancelRouteRequest()
    self.didFinishRouteLoad = false
    self.loadRoute(from: coordinate, originName: "시작 위치", showOriginPin: false)
    #endif
  }

  func mapView(_ mapView: MKMapView, rendererFor overlay: any MKOverlay) -> MKOverlayRenderer {
    guard let route = overlay as? MKPolyline, let line = self.routeOverlays[route] else {
      return MKOverlayRenderer(overlay: overlay)
    }

    let renderer = MKPolylineRenderer(polyline: route)
    renderer.strokeColor = self.routeColor(for: line.stopNumber).withAlphaComponent(0.75)
    renderer.lineDashPattern = line.isDashed ? [6, 9] : nil
    renderer.lineWidth = 5
    renderer.lineCap = .round
    renderer.lineJoin = .round
    return renderer
  }

  func mapView(_ mapView: MKMapView, viewFor annotation: any MKAnnotation) -> MKAnnotationView? {
    #if DEBUG
    let isUserLocation = annotation is MKUserLocation || annotation === self.debugLocationAnnotation
    #else
    let isUserLocation = annotation is MKUserLocation
    #endif
    if isUserLocation {
      guard let image = UIImage(named: "RouteGuidanceUserLocation") else { return nil }

      let identifier = "RouteGuidanceUserLocation"
      let marker = mapView.dequeueReusableAnnotationView(withIdentifier: identifier)
        ?? MKAnnotationView(annotation: annotation, reuseIdentifier: identifier)
      marker.annotation = annotation
      marker.image = image
      marker.displayPriority = .required
      marker.zPriority = .max
      marker.isAccessibilityElement = true
      marker.accessibilityLabel = "현재 위치"
      return marker
    }

    guard let point = annotation as? RoutePoint else { return nil }

    if let number = point.stopNumber {
      let pin = mapView.dequeueReusableAnnotationView(
        withIdentifier: RouteStopAnnotationView.reuseIdentifier,
        for: point
      ) as? RouteStopAnnotationView
      pin?.configure(number: number, title: point.title, fillColor: self.routeColor(for: number))
      return pin
    }

    let identifier = "RouteOrigin"
    let marker = mapView.dequeueReusableAnnotationView(withIdentifier: identifier)
      as? MKMarkerAnnotationView
      ?? MKMarkerAnnotationView(annotation: point, reuseIdentifier: identifier)
    marker.annotation = point
    marker.markerTintColor = UIColor(named: "locationCurrent") ?? .systemTeal
    marker.glyphTintColor = .white
    marker.glyphImage = UIImage(systemName: "location.fill")
    marker.accessibilityLabel = point.title
    marker.displayPriority = .required
    marker.titleVisibility = .visible
    return marker
  }
}

#if DEBUG
// MARK: - Debug route playback

private extension RouteGuidanceViewController {
  var hasDebugPlaybackPath: Bool {
    self.routeOverlays.values.contains { $0.stopNumber == self.nextStopNumber }
  }

  func configureDebugRoutePlaybackButton() {
    let button = self.debugRoutePlaybackButton
    var configuration = UIButton.Configuration.glass()
    configuration.baseForegroundColor = UIColor(named: "iconPrimary") ?? .label
    button.configuration = configuration
    button.translatesAutoresizingMaskIntoConstraints = false
    button.isHidden = true
    button.addTarget(
      self,
      action: #selector(self.debugRoutePlaybackButtonDidTap),
      for: .touchUpInside
    )
    self.view.insertSubview(button, belowSubview: self.bottomSheetContainer)

    let safeArea = self.view.safeAreaLayoutGuide
    NSLayoutConstraint.activate([
      button.leadingAnchor.constraint(
        equalTo: safeArea.leadingAnchor,
        constant: MapControlLayout.horizontalInset
      ),
      button.topAnchor.constraint(
        equalTo: safeArea.topAnchor,
        constant: MapControlLayout.verticalSpacing
      ),
      button.heightAnchor.constraint(equalToConstant: MapControlLayout.size),
    ])
  }

  func updateDebugRoutePlaybackButton(hasRoom: Bool) {
    let isPlaying = self.debugRoutePlaybackTask != nil
    let title = isPlaying ? "모의 주행 중지" : "모의 주행"
    let button = self.debugRoutePlaybackButton
    if button.configuration?.title != title {
      button.configuration?.title = title
    }
    button.isHidden = !hasRoom
    button.isEnabled = isPlaying || self.hasDebugPlaybackPath
  }

  @objc func debugRoutePlaybackButtonDidTap() {
    if self.debugRoutePlaybackTask != nil {
      self.stopDebugRoutePlayback()
      return
    }
    guard self.hasDebugPlaybackPath else { return }

    self.showedUserLocationBeforePlayback = self.mapView.showsUserLocation
    self.mapView.showsUserLocation = false
    self.debugRoutePlaybackTask = Task { [weak self] in
      await self?.playDebugRoute()
    }
    self.setUserTracking(true)
    self.updateMapControlsVisibility()
  }

  func playDebugRoute() async {
    let metersPerSecond = DebugRoutePlaybackPath.speedKilometersPerHour / 3.6
    var playback: (stopIndex: Int, path: DebugRoutePlaybackPath, startTime: TimeInterval)?

    while !Task.isCancelled, let content = self.routeContent, let nextLeg = content.nextLeg {
      let now = ProcessInfo.processInfo.systemUptime
      if let current = playback, current.stopIndex == content.nextStopIndex {
        let distance = (now - current.startTime) * metersPerSecond
        let coordinate = current.path.coordinate(at: distance)
        let location = self.updateDebugLocation(coordinate)
        if !self.advanceRouteIfArrived(at: location) && distance >= current.path.length {
          break
        }
      } else if self.hasDebugPlaybackPath {
        guard let segment = nextLeg.segment,
              let path = DebugRoutePlaybackPath(segment: segment, mode: content.transportMode)
        else {
          break
        }
        playback = (content.nextStopIndex, path, now)
        continue
      } else if self.didFinishRouteLoad {
        break
      }

      try? await Task.sleep(for: .milliseconds(100))
    }

    if !Task.isCancelled {
      self.stopDebugRoutePlayback()
    }
  }

  func updateDebugLocation(_ coordinate: CLLocationCoordinate2D) -> CLLocation {
    let needsAnnotation = self.debugLocation == nil
    let location = CLLocation(
      coordinate: coordinate,
      altitude: 0,
      horizontalAccuracy: 5,
      verticalAccuracy: -1,
      timestamp: .now
    )
    self.debugLocation = location
    self.debugLocationAnnotation.coordinate = coordinate
    if needsAnnotation {
      self.mapView.addAnnotation(self.debugLocationAnnotation)
    }
    self.followUserLocation(location)
    return location
  }

  func stopDebugRoutePlayback(restoreLocation: Bool = true) {
    guard let task = self.debugRoutePlaybackTask else { return }

    task.cancel()
    self.debugRoutePlaybackTask = nil
    self.debugLocation = nil
    self.mapView.removeAnnotation(self.debugLocationAnnotation)
    self.lastFollowedCoordinate = nil
    if restoreLocation {
      self.mapView.showsUserLocation = self.showedUserLocationBeforePlayback
      self.followUserLocation(self.mapView.userLocation.location)
      self.locationService.refresh()
    }
    self.updateMapControlsVisibility()
  }
}
#endif

// MARK: - UIGestureRecognizerDelegate

extension RouteGuidanceViewController: UIGestureRecognizerDelegate {
  func gestureRecognizer(
    _ gestureRecognizer: UIGestureRecognizer,
    shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
  ) -> Bool {
    true
  }
}

