import CoreLocation
import MapKit
import UIKit

final class RouteGuidanceViewController: UIViewController {

  @IBOutlet weak var mapView: MKMapView!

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

  private final class BoardingStop: MKPointAnnotation {
    static let reuseIdentifier = "RouteBoardingStop"

    let location: Coordinate

    init(location: Coordinate, name: String?) {
      self.location = location
      super.init()
      self.coordinate = CLLocationCoordinate2D(
        latitude: location.latitude,
        longitude: location.longitude
      )
      self.title = name?.isEmpty == false ? name : "승차 정류장"
    }
  }

  private struct LegLookup {
    let segment: RouteSegment?
    let transportMode: TransportMode
    var message: String? = nil
  }

  private struct RouteLine {
    let stopNumber: Int
    let isDashed: Bool
    let section: RouteGuidancePath.Section
  }

  private enum RouteMatching {
    static let maximumAccuracy: CLLocationAccuracy = 60
    static let minimumTolerance: CLLocationDistance = 25
    static let minimumSearchAdvance: CLLocationDistance = 65
    static let maximumSpeed: CLLocationSpeed = 50
  }

  private enum MapControlLayout {
    static let size: CGFloat = 44
    static let horizontalInset: CGFloat = 16
    static let verticalSpacing: CGFloat = 12
    static let userTrackingRadius: CLLocationDistance = 100
  }

  private let locationService = PlanningLocationService(usesContinuousUpdates: true)
  private let mapKitRouteService = MapKitRouteService()
  private lazy var kakaoTransitService = KakaoTransitService()
  private let userTrackingButton = UIButton(type: .system)
  private let userTrackingGlassView = UIVisualEffectView()
  private let routeOverviewButton = UIButton(type: .system)

  #if DEBUG
  private struct DebugRouteOrigin {
    let coordinate: Coordinate
    let name: String
    let showsPin: Bool
  }

  private struct DebugRouteSession {
    let originalContent: RouteGuidanceContent
    let originalOrigin: Coordinate?
    let originalStatus: String?
    let originalRouteWasLoaded: Bool
    let originalOriginPinWasVisible: Bool
    let originalUserLocationWasVisible: Bool
    let originalArrivalTimestamp: Date
    let originalRouteDistance: CLLocationDistance
    let originalMatchedLocation: CLLocation?
  }

  private struct DebugRouteCursor {
    let stopIndex: Int
    let path: RouteGuidancePath
    var distance: CLLocationDistance = 0
  }

  private let debugRouteControls = DebugRoutePlaybackControls()
  private var showsDebugRouteControls = false
  private let debugLocationAnnotation = MKPointAnnotation()
  private var debugRouteStart: DebugRouteOrigin?
  private var debugRouteSession: DebugRouteSession?
  private var debugRouteCursor: DebugRouteCursor?
  private var debugRoutePlaybackTask: Task<Void, Never>?
  private var debugLocation: CLLocation?
  private var debugSpeedMultiplier = 1
  private var debugPlaybackTickTime: TimeInterval = 0
  #endif

  private weak var bottomSheet: RouteBottomSheetViewController?
  private var userTrackingBottomConstraint: NSLayoutConstraint?
  private var isEndingGuidance = false

  private var request: RouteGuidanceRequest?
  private var routeContent: RouteGuidanceContent?
  private var routeStatus: String?
  private var isWaitingForLocation = false
  private var isLocationPermissionDenied = false
  private var routeTask: Task<Void, Never>?
  private var isGuidanceVisible = false
  private var didFinishRouteLoad = false
  private var isFollowingUserLocation = false
  private var lastFollowedCoordinate: Coordinate?
  private var lastArrivalTimestamp = Date.distantPast

  private var routeOrigin: Coordinate?
  private var routePoints: [RoutePoint] = []
  private var boardingStops: [BoardingStop] = []
  private var targetBoardingStop: BoardingStop?
  private var routeOverlays: [MKPolyline: RouteLine] = [:]
  private var activeRoutePath: RouteGuidancePath?
  private var activeRouteDistance: CLLocationDistance = 0
  private var lastMatchedRouteLocation: CLLocation?

  private static let arrivalRadius: CLLocationDistance = 50
  private static let maximumArrivalLocationAge: TimeInterval = 30

  private var nextStopIndex: Int { self.routeContent?.nextStopIndex ?? 0 }
  private var nextStopNumber: Int { self.nextStopIndex + 1 }

  private var sheetTop: CGFloat {
    guard let window = self.view.window,
          let sheetView = self.bottomSheet?.sheetPresentationController?.presentedView,
          sheetView.window === window
    else {
      return self.view.safeAreaLayoutGuide.layoutFrame.maxY
    }
    return sheetView.convert(sheetView.bounds, to: self.view).minY
  }

  /// 저장된 이동 수단과 방문 순서로 현재 위치에서 경로를 조회한다.
  func configure(plan: RoutePlan, origin: Coordinate? = nil) {
    self.request = RouteGuidanceRequest(
      transportMode: plan.transportMode,
      stops: plan.stops,
      origin: origin
    )
    self.isEndingGuidance = false
    guard self.isViewLoaded else { return }

    self.resetRoute()
    if self.isGuidanceVisible {
      self.showRouteOverview(animated: false)
      self.locationService.refresh()
    }
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    self.mapView.register(
      RouteStopAnnotationView.self,
      forAnnotationViewWithReuseIdentifier: RouteStopAnnotationView.reuseIdentifier
    )
    self.mapView.register(
      MKMarkerAnnotationView.self,
      forAnnotationViewWithReuseIdentifier: BoardingStop.reuseIdentifier
    )
    self.mapView.delegate = self
    self.mapView.showsCompass = false
    self.configureUserTrackingButton()
    self.configureRouteOverviewButton()
    #if DEBUG
    self.configureDebugRouteControls()
    #endif
    self.locationService.onStateChange = { [weak self] state in
      self?.locationDidChange(state)
    }
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(self.refreshGuidanceLocation),
      name: UIApplication.didBecomeActiveNotification,
      object: nil
    )
    self.resetRoute()
  }

  @objc private func refreshGuidanceLocation() {
    guard self.isGuidanceVisible else { return }
    self.locationService.refresh()
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    guard !self.isEndingGuidance else { return }

    self.isGuidanceVisible = true
    self.presentBottomSheet()
    if !self.didFinishRouteLoad {
      self.showRouteOverview(animated: false)
    }
    self.locationService.activate()
  }

  override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    self.isGuidanceVisible = false
    #if DEBUG
    self.endDebugRouteSession(returnToGPS: false)
    #endif
    self.setUserTracking(false)
    self.locationService.deactivate()
    self.mapView.showsUserLocation = false
    self.updateMapControlsVisibility()
    self.cancelRouteRequest()
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    self.updateMapControlsVisibility()
  }

  private func presentBottomSheet() {
    guard self.presentedViewController == nil,
          let bottomSheet = self.storyboard?.instantiateViewController(
            withIdentifier: RouteBottomSheetViewController.storyboardIdentifier
          ) as? RouteBottomSheetViewController
    else {
      return
    }

    bottomSheet.configurePresentation()
    self.bottomSheet = bottomSheet
    bottomSheet.onLayoutChange = { [weak self] in
      self?.updateMapControlsVisibility()
    }
    bottomSheet.onEndGuidance = { [weak self] in self?.endGuidance() }
    #if DEBUG
    bottomSheet.onDebugToolbarToggle = { [weak self] in
      guard let self else { return }
      self.showsDebugRouteControls = self.debugRouteControls.isHidden
      if self.showsDebugRouteControls {
        self.bottomSheet?.collapseForDebugToolbar()
      }
      self.updateMapControlsVisibility()
    }
    #endif

    self.renderBottomSheet()
    self.present(bottomSheet, animated: false) { [weak self] in
      self?.updateMapControlsVisibility()
    }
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
    self.view.addSubview(glassView)

    let button = self.userTrackingButton
    button.tintColor = UIColor(named: "iconPrimary") ?? .label
    button.accessibilityLabel = "현재 위치"
    button.addTarget(self, action: #selector(self.userTrackingButtonDidTap), for: .touchUpInside)
    self.updateUserTrackingButton()
    button.translatesAutoresizingMaskIntoConstraints = false
    let contentView = glassView.contentView
    contentView.addSubview(button)
    let bottomConstraint = glassView.bottomAnchor.constraint(equalTo: self.view.bottomAnchor)
    self.userTrackingBottomConstraint = bottomConstraint

    NSLayoutConstraint.activate([
      glassView.leadingAnchor.constraint(
        equalTo: self.view.safeAreaLayoutGuide.leadingAnchor,
        constant: MapControlLayout.horizontalInset
      ),
      bottomConstraint,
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
    let image = isFollowing ? UIImage(named: "RouteGuidanceLocation") : UIImage(systemName: "location")
    self.userTrackingButton.setImage(image, for: .normal)
    if self.isLocationPermissionDenied {
      self.userTrackingButton.accessibilityLabel = "위치 권한 설정"
      self.userTrackingButton.accessibilityValue = nil
      return
    }
    self.userTrackingButton.accessibilityLabel = "현재 위치"
    self.userTrackingButton.accessibilityValue = isFollowing ? "추적 중" : "추적 꺼짐"
  }

  @objc private func userTrackingButtonDidTap() {
    if self.isLocationPermissionDenied,
       let url = URL(string: UIApplication.openSettingsURLString) {
      UIApplication.shared.open(url)
      return
    }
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
      if self.debugRouteSession != nil {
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
    self.view.addSubview(button)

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
    let sheetTop = self.sheetTop
    let bottomOffset = sheetTop - self.view.bounds.maxY - MapControlLayout.verticalSpacing
    if self.userTrackingBottomConstraint?.constant != bottomOffset {
      self.userTrackingBottomConstraint?.constant = bottomOffset
    }
    let mapHeight = sheetTop - self.view.safeAreaLayoutGuide.layoutFrame.minY
    let hasRoomForButton = mapHeight >= MapControlLayout.size + MapControlLayout.verticalSpacing
    #if DEBUG
    let showsTrackingButton = self.mapView.showsUserLocation || self.debugRouteSession != nil
    let debugControlsHeight = DebugRoutePlaybackControls.height + MapControlLayout.verticalSpacing
    let trackingClearance = MapControlLayout.size + MapControlLayout.verticalSpacing
      + DebugRoutePlaybackControls.mapControlSpacing
    let availableHeight = mapHeight - (showsTrackingButton ? trackingClearance : 0)
    self.debugRouteControls.isHidden = !self.showsDebugRouteControls
      || availableHeight < debugControlsHeight
    self.updateDebugRouteControls()
    #else
    let showsTrackingButton = self.mapView.showsUserLocation
    #endif
    self.userTrackingGlassView.isHidden = (!showsTrackingButton && !self.isLocationPermissionDenied)
      || !hasRoomForButton
    self.routeOverviewButton.isHidden = self.routeOverlays.isEmpty || !hasRoomForButton
  }

  @objc private func routeOverviewButtonDidTap() {
    self.setUserTracking(false)
    self.showRouteOverview(animated: true)
  }

  // MARK: - Route Loading

  private func locationDidChange(_ state: PlanningLocationService.State) {
    #if DEBUG
    guard self.debugRouteSession == nil else { return }
    #endif
    self.isLocationPermissionDenied = false
    switch state {
    case .locating:
      self.isWaitingForLocation = true
      self.mapView.showsUserLocation = true
    case .available:
      self.isWaitingForLocation = false
      self.mapView.showsUserLocation = true
    case .awaitingAuthorization, .denied:
      self.isWaitingForLocation = false
      self.setUserTracking(false)
      self.mapView.showsUserLocation = false
      if case .denied = state, self.routeContent?.nextLeg != nil {
        self.isLocationPermissionDenied = true
      }
    case .failed:
      self.isWaitingForLocation = false
    }
    self.updateUserTrackingButton()
    self.updateMapControlsVisibility()

    guard self.isGuidanceVisible,
          let request = self.request,
          self.routeContent?.nextLeg != nil
    else {
      return
    }

    switch state {
    case .available(let coordinate):
      guard self.routeOrigin == nil || (self.routeTask == nil && !self.didFinishRouteLoad)
      else { return }
      if let location = self.mapView.userLocation.location,
         self.advanceRouteIfArrived(at: location) {
        return
      }
      self.loadRouteFromCurrentLocation(coordinate)
    case .denied, .failed:
      guard self.routeTask == nil, !self.didFinishRouteLoad else {
        self.renderBottomSheet()
        return
      }
      self.loadRoute(from: request.origin, originName: "출발 위치", showOriginPin: true)
    case .awaitingAuthorization, .locating:
      guard self.routeOrigin == nil else { return }
      self.routeStatus = "출발 위치를 확인하는 중입니다."
      self.renderBottomSheet()
    }
  }

  private func loadRouteFromCurrentLocation(_ coordinate: Coordinate) {
    self.isWaitingForLocation = false
    self.cancelRouteRequest()
    self.didFinishRouteLoad = false
    self.loadRoute(from: coordinate, originName: "시작 위치", showOriginPin: false)
  }

  private func resetRoute() {
    #if DEBUG
    self.showsDebugRouteControls = false
    self.clearDebugRouteSession()
    self.debugRouteStart = nil
    #endif
    self.cancelRouteRequest()
    self.clearRouteOverlays()
    self.lastArrivalTimestamp = .distantPast
    self.routeOrigin = nil
    self.didFinishRouteLoad = false
    self.routeStatus = nil
    self.isWaitingForLocation = false

    self.routeContent = self.request.map { request in
      RouteGuidanceContent(
        transportMode: request.transportMode,
        arrivalDate: nil,
        legs: request.stops.map {
          RouteGuidanceContent.Leg(
            destination: $0,
            transportMode: request.transportMode,
            segment: nil
          )
        }
      )
    }
    self.showRoutePoints(stops: self.request?.stops ?? [])
    self.renderBottomSheet()
  }

  private func loadRoute(from origin: Coordinate?, originName: String, showOriginPin: Bool) {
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
      #if DEBUG
      if self.debugRouteSession == nil, let origin {
        self.debugRouteStart = DebugRouteOrigin(
          coordinate: origin,
          name: originName,
          showsPin: showOriginPin
        )
      }
      #endif
    }
    self.routeContent = content
    self.routeOrigin = origin
    self.clearRouteOverlays()
    self.showRoutePoints(stops: request.stops, origin: showOriginPin ? origin : nil)
    let missingOriginMessage: String? = if origin != nil {
      nil
    } else if self.isLocationPermissionDenied {
      "첫 방문지까지 안내하려면 위치 권한을 허용해 주세요."
    } else {
      "현재 위치가 확인되면 첫 방문지까지 자동으로 안내합니다."
    }
    self.routeStatus = origin == nil && content.nextStopIndex + 1 < content.legs.count
      ? "방문지 사이 경로를 불러오는 중입니다."
      : missingOriginMessage ?? "경로를 찾는 중입니다."

    self.routeTask = Task { [weak self, content] in
      var updatedContent = content
      var departure = origin
      var firstIssue: String?

      for index in content.legs.indices.dropFirst(content.nextStopIndex) {
        let stop = content.legs[index].destination
        guard let start = departure else {
          departure = stop.coordinate
          continue
        }
        guard !Task.isCancelled,
              let lookup = await self?.lookupSegment(
                from: start,
                to: stop,
                mode: request.transportMode
              ),
              !Task.isCancelled,
              let self
        else {
          return
        }

        let segment = lookup.segment
        updatedContent.legs[index] = RouteGuidanceContent.Leg(
          destination: stop,
          transportMode: lookup.transportMode,
          segment: segment
        )
        if let segment, index == content.nextStopIndex {
          updatedContent.arrivalDate = Date().addingTimeInterval(segment.expectedTravelTime)
        }
        departure = stop.coordinate
        if firstIssue == nil {
          firstIssue = lookup.message
        }

        self.routeContent = updatedContent
        if let segment {
          self.showSegment(segment, mode: lookup.transportMode, stopNumber: index + 1)
        }
        self.renderBottomSheet()
      }

      guard !Task.isCancelled, let self else { return }
      self.routeTask = nil
      self.didFinishRouteLoad = true
      self.routeStatus = firstIssue ?? missingOriginMessage
      self.renderBottomSheet()
      if !self.isFollowingUserLocation {
        self.showRouteOverview(animated: true)
      }
    }
    self.renderBottomSheet()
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
      return LegLookup(
        segment: RouteSegment(distanceMeters: 0, expectedTravelTime: 0, polyline: [], steps: []),
        transportMode: mode
      )
    }

    do {
      let transportMode: TransportMode
      let segment: RouteSegment?
      if mode == .bus,
         let transit = try await self.kakaoTransitService.fetchBusRoutes(
           from: origin,
           to: stop.coordinate
         ).first {
        transportMode = .bus
        segment = try await self.mapKitRouteService.resolvingTransitWalkingPaths(
          in: transit,
          from: origin,
          to: stop.coordinate
        )
      } else {
        transportMode = mode == .bus ? .walking : mode
        segment = try await self.mapKitRouteService.route(
          from: origin,
          to: stop.coordinate,
          mode: transportMode
        )
      }

      guard let segment else {
        return LegLookup(
          segment: nil,
          transportMode: transportMode,
          message: "\(stop.name)까지의 경로가 없습니다."
        )
      }
      let hasRouteLine = transportMode == .bus
        ? segment.steps.contains { $0.polyline.count > 1 }
        : segment.polyline.count > 1
      let message = !hasRouteLine
        ? "\(stop.name)까지의 경로선을 표시할 수 없습니다."
        : nil
      return LegLookup(segment: segment, transportMode: transportMode, message: message)
    } catch KakaoTransitServiceError.missingRESTAPIKey,
            HTTPClientError.unexpectedStatusCode(401),
            HTTPClientError.unexpectedStatusCode(403) {
      return LegLookup(
        segment: nil,
        transportMode: mode,
        message: "카카오맵 버스 경로 조회 설정을 확인해 주세요."
      )
    } catch {
      return LegLookup(
        segment: nil,
        transportMode: mode,
        message: "\(stop.name)까지의 경로를 불러오지 못했습니다."
      )
    }
  }

  private func cancelRouteRequest() {
    self.routeTask?.cancel()
    self.routeTask = nil
    self.mapKitRouteService.cancel()
  }

  private func renderBottomSheet() {
    let isLoading = self.routeTask != nil || (self.routeOrigin == nil && self.isWaitingForLocation)
    self.bottomSheet?.render(
      self.routeContent,
      statusMessage: self.routeStatus,
      isLoading: isLoading && self.routeContent?.nextLeg != nil
    )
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
    let isActive = stopNumber == self.nextStopNumber
    let firstBoardingStop = mode == .bus ? self.showBoardingStops(in: segment) : nil
    guard let path = RouteGuidancePath(segment: segment, mode: mode) else {
      if isActive {
        self.setTargetBoardingStop(at: firstBoardingStop)
      }
      return
    }

    if isActive {
      self.activeRoutePath = path
      self.setTargetBoardingStop(at: path.nextBoardingStop(at: self.activeRouteDistance))
    }
    // 같은 안내 구간의 버스 경로선 위에 도보 점선을 표시한다.
    let sections = mode == .bus
      ? path.sections.filter { $0.transportMode != .walking }
        + path.sections.filter { $0.transportMode == .walking }
      : path.sections
    for (index, section) in sections.enumerated() {
      let overlay = section.polyline
      self.routeOverlays[overlay] = RouteLine(
        stopNumber: stopNumber,
        isDashed: mode == .bus && section.transportMode == .walking,
        section: section
      )
      if isActive {
        self.mapView.addOverlay(overlay, level: .aboveRoads)
      } else {
        self.mapView.insertOverlay(overlay, at: index, level: .aboveRoads)
      }
    }
    if isActive {
      if self.mapView.showsUserLocation, let location = self.mapView.userLocation.location {
        self.updateRouteProgress(at: location)
      }
      #if DEBUG
      self.prepareDebugRouteCursor()
      #endif
    }
    self.updateMapControlsVisibility()
  }

  private func showBoardingStops(in segment: RouteSegment) -> Coordinate? {
    var firstLocation: Coordinate?
    for step in segment.steps where step.transportMode == .bus {
      // 정류장 이름과 별도로 제공되는 버스 경로의 첫 좌표를 승차 지점으로 사용한다.
      guard let location = step.polyline.first(where: \.isValid) else { continue }
      firstLocation = firstLocation ?? location
      guard !self.boardingStops.contains(where: { $0.location == location }) else { continue }
      let name = step.busRide?.stops.first?.trimmingCharacters(in: .whitespacesAndNewlines)
      let stop = BoardingStop(location: location, name: name)
      self.boardingStops.append(stop)
      self.mapView.addAnnotation(stop)
    }
    return firstLocation
  }

  private func setTargetBoardingStop(at location: Coordinate?) {
    let previous = self.targetBoardingStop
    let target = location.flatMap { location in
      self.boardingStops.first { $0.location == location }
    }
    guard previous !== target else { return }

    self.targetBoardingStop = target
    for stop in [previous, target].compactMap({ $0 }) {
      let marker = self.mapView.view(for: stop) as? MKMarkerAnnotationView
      marker?.markerTintColor = self.boardingStopColor(for: stop)
    }
  }

  private func boardingStopColor(for stop: BoardingStop) -> UIColor {
    if stop === self.targetBoardingStop {
      return UIColor(named: "brandPrimary") ?? .systemOrange
    }
    return UIColor(white: 0.4, alpha: 1)
  }

  private func canMatchRouteLocation(_ location: CLLocation) -> Bool {
    CLLocationCoordinate2DIsValid(location.coordinate)
      && (0...RouteMatching.maximumAccuracy).contains(location.horizontalAccuracy)
      && abs(location.timestamp.timeIntervalSinceNow) <= Self.maximumArrivalLocationAge
  }

  @discardableResult
  private func updateRouteProgress(at location: CLLocation) -> Bool {
    guard let path = self.activeRoutePath, self.canMatchRouteLocation(location) else {
      return false
    }

    let tolerance = max(RouteMatching.minimumTolerance, location.horizontalAccuracy)
    let lowerBound = max(0, self.activeRouteDistance - tolerance)
    var upperBound = path.length
    if let previous = self.lastMatchedRouteLocation {
      let elapsed = location.timestamp.timeIntervalSince(previous.timestamp)
      guard elapsed > 0 else { return true }

      let advance = max(
        RouteMatching.minimumSearchAdvance,
        elapsed * RouteMatching.maximumSpeed,
        location.distance(from: previous) * 2 + tolerance
      )
      upperBound = min(path.length, self.activeRouteDistance + advance)
    }

    guard let distance = path.distance(
      near: location.coordinate,
      within: lowerBound...upperBound,
      tolerance: tolerance
    ) else {
      return false
    }

    self.lastMatchedRouteLocation = location
    self.setActiveRouteDistance(max(self.activeRouteDistance, distance))
    return true
  }

  private func setActiveRouteDistance(_ distance: CLLocationDistance) {
    guard let path = self.activeRoutePath else { return }
    self.activeRouteDistance = min(max(0, distance), path.length)
    self.setTargetBoardingStop(at: path.nextBoardingStop(at: self.activeRouteDistance))
    for section in path.sections {
      guard let renderer = self.mapView.renderer(for: section.polyline) as? MKOverlayPathRenderer
      else {
        continue
      }
      self.trimRouteRenderer(renderer, section: section)
    }
  }

  private func trimRouteRenderer(
    _ renderer: MKOverlayPathRenderer,
    section: RouteGuidancePath.Section
  ) {
    let start = section.strokeStart(at: self.activeRouteDistance)
    if let dottedRenderer = renderer as? DottedRouteRenderer {
      dottedRenderer.trim(from: start)
    } else if let polylineRenderer = renderer as? MKPolylineRenderer,
              polylineRenderer.strokeStart != start {
      polylineRenderer.strokeStart = start
      polylineRenderer.alpha = start < 1 ? 1 : 0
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
    self.mapView.removeAnnotations(self.boardingStops)
    self.boardingStops.removeAll()
    self.targetBoardingStop = nil
    self.activeRoutePath = nil
    self.activeRouteDistance = 0
    self.lastMatchedRouteLocation = nil
    self.updateMapControlsVisibility()
  }

  private func showRouteOverview(animated: Bool) {
    var bounds = self.routeOverlays.keys.reduce(MKMapRect.null) {
      $0.union($1.boundingMapRect)
    }
    var coordinates = self.routePoints.map(\.coordinate) + self.boardingStops.map(\.coordinate)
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
    let sheetTop = self.mapView.convert(CGPoint(x: 0, y: self.sheetTop), from: self.view).y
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

  private func endGuidance() {
    guard !self.isEndingGuidance else { return }

    self.isEndingGuidance = true
    self.dismiss(animated: true) { [weak self] in
      self?.showHomeAfterGuidance()
    }
  }

  private func showHomeAfterGuidance() {
    if let tabBarController = self.tabBarController, self.selectHome(in: tabBarController) {
      if let navigation = self.navigationController,
         navigation.viewControllers.first is RecentRoutesViewController {
        navigation.popToRootViewController(animated: false)
      }
      return
    }

    if let navigation = self.navigationController,
       let presenter = navigation.presentingViewController,
       let tabs = (presenter as? UITabBarController) ?? presenter.tabBarController,
       self.selectHome(in: tabs) {
      navigation.dismiss(animated: true)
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
    guard self.debugRouteSession == nil else { return }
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
    if self.routeOrigin == nil,
       abs(location.timestamp.timeIntervalSinceNow) <= Self.maximumArrivalLocationAge {
      let coordinate = Coordinate(
        latitude: location.coordinate.latitude,
        longitude: location.coordinate.longitude
      )
      if coordinate.isValid {
        self.loadRouteFromCurrentLocation(coordinate)
        return
      }
    }
    if self.updateRouteProgress(at: location) { return }

    #if targetEnvironment(simulator)
    guard self.canMatchRouteLocation(location) else { return }
    let coordinate = Coordinate(
      latitude: location.coordinate.latitude,
      longitude: location.coordinate.longitude
    )
    guard coordinate.isValid else { return }

    let hasOriginPin = self.routePoints.contains { $0.stopNumber == nil }
    guard self.routeOrigin != coordinate || hasOriginPin else { return }

    self.loadRouteFromCurrentLocation(coordinate)
    #endif
  }

  func mapView(_ mapView: MKMapView, rendererFor overlay: any MKOverlay) -> MKOverlayRenderer {
    guard let route = overlay as? MKPolyline, let line = self.routeOverlays[route] else {
      return MKOverlayRenderer(overlay: overlay)
    }

    let renderer: MKOverlayPathRenderer = line.isDashed
      ? DottedRouteRenderer(section: line.section)
      : MKPolylineRenderer(polyline: route)
    renderer.strokeColor = self.routeColor(for: line.stopNumber).withAlphaComponent(0.75)
    renderer.lineDashPattern = line.isDashed ? [1, 8] : nil
    renderer.lineWidth = line.isDashed ? 3 : 5
    renderer.lineCap = .round
    renderer.lineJoin = .round
    if line.stopNumber == self.nextStopNumber {
      self.trimRouteRenderer(renderer, section: line.section)
    }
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

    if let stop = annotation as? BoardingStop {
      let marker = mapView.dequeueReusableAnnotationView(
        withIdentifier: BoardingStop.reuseIdentifier,
        for: stop
      ) as? MKMarkerAnnotationView
      marker?.glyphImage = UIImage(systemName: "bus")
      marker?.glyphTintColor = .white
      marker?.markerTintColor = self.boardingStopColor(for: stop)
      marker?.titleVisibility = .hidden
      marker?.displayPriority = .required
      marker?.accessibilityLabel = stop.title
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
    marker.glyphImage = UIImage(named: "RouteGuidanceLocation")
    marker.accessibilityLabel = point.title
    marker.displayPriority = .required
    marker.titleVisibility = .visible
    return marker
  }

  func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
    guard view.annotation is BoardingStop, let marker = view as? MKMarkerAnnotationView
    else { return }
    marker.titleVisibility = .visible
  }

  func mapView(_ mapView: MKMapView, didDeselect view: MKAnnotationView) {
    guard view.annotation is BoardingStop, let marker = view as? MKMarkerAnnotationView
    else { return }
    marker.titleVisibility = .hidden
  }
}

private final class DottedRouteRenderer: MKOverlayPathRenderer {
  private let section: RouteGuidancePath.Section
  private var start: CGFloat = 0

  init(section: RouteGuidancePath.Section) {
    self.section = section
    super.init(overlay: section.polyline)
  }

  func trim(from start: CGFloat) {
    guard self.start != start else { return }
    self.start = start
    self.invalidatePath()
  }

  override func createPath() {
    // 점선에는 strokeStart 대신 남은 좌표로 경로를 만들어 적용한다.
    let points = self.section.remainingPoints(from: self.start)
    let path = CGMutablePath()
    if let first = points.first {
      path.move(to: self.point(for: first))
      for point in points.dropFirst() {
        path.addLine(to: self.point(for: point))
      }
    }
    self.path = path
  }
}

#if DEBUG
// MARK: - Debug route playback

private extension RouteGuidanceViewController {
  var hasDebugPlaybackPath: Bool {
    self.activeRoutePath != nil
  }

  var canPlayDebugRoute: Bool {
    guard self.routeContent?.nextLeg != nil else { return false }
    if let cursor = self.debugRouteCursor, cursor.stopIndex == self.nextStopIndex {
      return cursor.distance < cursor.path.length
    }
    return self.hasDebugPlaybackPath || (self.debugRouteSession != nil && !self.didFinishRouteLoad)
  }

  var canSkipDebugRoute: Bool {
    guard let cursor = self.debugRouteCursor,
          cursor.stopIndex == self.nextStopIndex,
          let leg = self.routeContent?.nextLeg
    else {
      return false
    }
    if leg.transportMode == .bus {
      return cursor.path.boardingDistance(after: cursor.distance) != nil
    }
    return cursor.distance < cursor.path.length
  }

  func configureDebugRouteControls() {
    let controls = self.debugRouteControls
    for (item, action) in [
      (controls.playPauseItem, #selector(self.debugRoutePlayPauseButtonDidTap)),
      (controls.stopItem, #selector(self.debugRouteStopButtonDidTap)),
      (controls.restartItem, #selector(self.restartDebugRoute)),
      (controls.nextItem, #selector(self.skipDebugRoute)),
    ] {
      item.target = self
      item.action = action
    }
    self.updateDebugRouteSpeedMenu()
    self.view.addSubview(controls)

    let safeArea = self.view.safeAreaLayoutGuide
    let width = controls.widthAnchor.constraint(
      equalToConstant: DebugRoutePlaybackControls.preferredWidth
    )
    width.priority = .defaultHigh
    NSLayoutConstraint.activate([
      controls.leadingAnchor.constraint(
        equalTo: safeArea.leadingAnchor,
        constant: MapControlLayout.horizontalInset
      ),
      controls.topAnchor.constraint(
        equalTo: safeArea.topAnchor,
        constant: MapControlLayout.verticalSpacing
      ),
      controls.trailingAnchor.constraint(
        lessThanOrEqualTo: self.routeOverviewButton.leadingAnchor,
        constant: -DebugRoutePlaybackControls.mapControlSpacing
      ),
      controls.heightAnchor.constraint(equalToConstant: DebugRoutePlaybackControls.height),
      width,
    ])
  }

  func updateDebugRouteControls() {
    let hasSession = self.debugRouteSession != nil
    let isPlaying = self.debugRoutePlaybackTask != nil
    let controls = self.debugRouteControls
    controls.updatePlayback(isPlaying: isPlaying, canPlay: self.canPlayDebugRoute)
    controls.stopItem.isEnabled = hasSession
    controls.restartItem.isEnabled = self.debugRouteStart != nil
      && (hasSession || self.hasDebugPlaybackPath)
    controls.nextItem.isEnabled = self.canSkipDebugRoute
  }

  func updateDebugRouteSpeedMenu() {
    self.debugRouteControls.updateSpeed(self.debugSpeedMultiplier) { [weak self] speed in
      guard let self else { return }
      if self.debugRoutePlaybackTask != nil {
        self.updateDebugRoutePlayback()
      }
      self.debugSpeedMultiplier = speed
      self.updateDebugRouteSpeedMenu()
    }
  }

  func beginDebugRouteSession() {
    guard self.debugRouteSession == nil, let content = self.routeContent else { return }
    self.debugRouteSession = DebugRouteSession(
      originalContent: content,
      originalOrigin: self.routeOrigin,
      originalStatus: self.routeStatus,
      originalRouteWasLoaded: self.didFinishRouteLoad,
      originalOriginPinWasVisible: self.routePoints.contains { $0.stopNumber == nil },
      originalUserLocationWasVisible: self.mapView.showsUserLocation,
      originalArrivalTimestamp: self.lastArrivalTimestamp,
      originalRouteDistance: self.activeRouteDistance,
      originalMatchedLocation: self.lastMatchedRouteLocation
    )
    self.mapView.showsUserLocation = false
    self.setActiveRouteDistance(0)
    self.setUserTracking(true)
    self.updateMapControlsVisibility()
  }

  @objc func debugRoutePlayPauseButtonDidTap() {
    if self.debugRoutePlaybackTask == nil {
      self.playDebugRoute()
    } else {
      self.pauseDebugRoute()
    }
  }

  func playDebugRoute() {
    guard self.debugRoutePlaybackTask == nil, self.canPlayDebugRoute else { return }
    self.beginDebugRouteSession()
    self.debugPlaybackTickTime = ProcessInfo.processInfo.systemUptime
    self.debugRoutePlaybackTask = Task { [weak self] in
      while !Task.isCancelled {
        try? await Task.sleep(for: .milliseconds(100))
        guard !Task.isCancelled else { return }
        self?.updateDebugRoutePlayback()
      }
    }
    self.updateDebugRoutePlayback()
  }

  func pauseDebugRoute() {
    self.debugRoutePlaybackTask?.cancel()
    self.debugRoutePlaybackTask = nil
    self.updateDebugRouteControls()
  }

  @objc func debugRouteStopButtonDidTap() {
    self.endDebugRouteSession(returnToGPS: true)
  }

  @objc func restartDebugRoute() {
    guard let origin = self.debugRouteStart, var content = self.routeContent else { return }
    self.beginDebugRouteSession()
    self.pauseDebugRoute()
    self.debugRouteCursor = nil
    self.cancelRouteRequest()
    content.nextStopIndex = 0
    self.routeContent = content
    self.lastArrivalTimestamp = .distantPast
    self.didFinishRouteLoad = false
    self.setUserTracking(true)
    self.updateDebugLocation(CLLocationCoordinate2D(
      latitude: origin.coordinate.latitude,
      longitude: origin.coordinate.longitude
    ))
    self.loadRoute(
      from: origin.coordinate,
      originName: origin.name,
      showOriginPin: origin.showsPin
    )
    self.playDebugRoute()
  }

  @objc func skipDebugRoute() {
    guard self.canSkipDebugRoute,
          var cursor = self.debugRouteCursor,
          let leg = self.routeContent?.nextLeg
    else {
      return
    }

    self.debugPlaybackTickTime = ProcessInfo.processInfo.systemUptime
    if leg.transportMode == .bus {
      guard let distance = cursor.path.boardingDistance(after: cursor.distance) else { return }
      cursor.distance = distance
      self.debugRouteCursor = cursor
      self.setActiveRouteDistance(distance)
      self.updateDebugLocation(cursor.path.coordinate(at: distance))
    } else {
      let destination = leg.destination.coordinate
      let location = self.updateDebugLocation(CLLocationCoordinate2D(
        latitude: destination.latitude,
        longitude: destination.longitude
      ))
      self.advanceDebugRoute(at: location)
    }
    self.updateDebugRouteControls()
  }

  func prepareDebugRouteCursor() {
    guard self.debugRouteSession != nil, self.debugRouteCursor == nil,
          let path = self.activeRoutePath
    else {
      return
    }
    self.debugRouteCursor = DebugRouteCursor(stopIndex: self.nextStopIndex, path: path)
    self.debugPlaybackTickTime = ProcessInfo.processInfo.systemUptime
  }

  func updateDebugRoutePlayback() {
    self.prepareDebugRouteCursor()
    guard var cursor = self.debugRouteCursor else {
      if self.didFinishRouteLoad { self.pauseDebugRoute() }
      self.updateDebugRouteControls()
      return
    }

    let now = ProcessInfo.processInfo.systemUptime
    let elapsed = now - self.debugPlaybackTickTime
    self.debugPlaybackTickTime = now
    let baseSpeed = RouteGuidancePath.speedKilometersPerHour / 3.6
    let distance = cursor.distance + elapsed * baseSpeed * Double(self.debugSpeedMultiplier)
    cursor.distance = min(distance, cursor.path.length)
    self.debugRouteCursor = cursor
    self.setActiveRouteDistance(cursor.distance)

    let location = self.updateDebugLocation(cursor.path.coordinate(at: cursor.distance))
    let didArrive = self.advanceDebugRoute(at: location)
    if self.routeContent?.nextLeg == nil || (!didArrive && cursor.distance >= cursor.path.length) {
      self.pauseDebugRoute()
    }
    self.updateDebugRouteControls()
  }

  @discardableResult
  func advanceDebugRoute(at location: CLLocation) -> Bool {
    guard self.advanceRouteIfArrived(at: location) else { return false }
    self.debugRouteCursor = nil
    return true
  }

  @discardableResult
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

  func clearDebugRouteSession() {
    guard self.debugRouteSession != nil else { return }

    self.pauseDebugRoute()
    self.debugRouteSession = nil
    self.debugRouteCursor = nil
    self.debugLocation = nil
    self.mapView.removeAnnotation(self.debugLocationAnnotation)
    self.lastFollowedCoordinate = nil
  }

  func endDebugRouteSession(returnToGPS: Bool) {
    guard let session = self.debugRouteSession else { return }
    self.clearDebugRouteSession()
    self.cancelRouteRequest()
    let content = session.originalContent
    self.routeContent = content
    self.routeOrigin = session.originalOrigin
    self.routeStatus = session.originalStatus
    self.lastArrivalTimestamp = session.originalArrivalTimestamp
    self.didFinishRouteLoad = session.originalRouteWasLoaded
    self.clearRouteOverlays()
    self.showRoutePoints(
      stops: self.request?.stops ?? [],
      origin: session.originalOriginPinWasVisible ? session.originalOrigin : nil
    )
    for index in content.legs.indices.dropFirst(content.nextStopIndex) {
      let leg = content.legs[index]
      guard let segment = leg.segment else { continue }
      self.showSegment(segment, mode: leg.transportMode, stopNumber: index + 1)
    }
    self.lastMatchedRouteLocation = session.originalMatchedLocation
    self.setActiveRouteDistance(session.originalRouteDistance)
    self.renderBottomSheet()
    if returnToGPS {
      self.mapView.showsUserLocation = session.originalUserLocationWasVisible
      self.setUserTracking(true)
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

