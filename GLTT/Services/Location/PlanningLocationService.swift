import CoreLocation

/// 일정 만들기 화면에서 권한을 확인하고 현재 위치를 한 번 요청한다.
final class PlanningLocationService: NSObject {
  enum State {
    case awaitingAuthorization
    case locating
    case available(Coordinate)
    case denied
    case failed
  }

  var onStateChange: ((State) -> Void)?

  private let manager = CLLocationManager()
  private var coordinate: Coordinate?
  private var didRequestAuthorization = false
  private var locationTimeout: Task<Void, Never>?
  private var isActive = false

  override init() {
    super.init()
    self.manager.delegate = self
    self.manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
  }

  func activate() {
    self.isActive = true
    self.refresh()
  }

  func deactivate() {
    self.isActive = false
    self.cancelLocationRequest()
  }

  func refresh() {
    guard self.isActive else { return }

    switch self.manager.authorizationStatus {
    case .notDetermined:
      self.cancelLocationRequest()
      self.coordinate = nil
      self.onStateChange?(.awaitingAuthorization)
      guard !self.didRequestAuthorization else { return }
      self.didRequestAuthorization = true
      self.manager.requestWhenInUseAuthorization()
    case .authorizedAlways, .authorizedWhenInUse:
      if let coordinate = self.coordinate {
        self.onStateChange?(.available(coordinate))
      } else {
        self.requestLocation()
      }
    case .denied, .restricted:
      self.cancelLocationRequest()
      self.coordinate = nil
      self.onStateChange?(.denied)
    @unknown default:
      self.cancelLocationRequest()
      self.coordinate = nil
      self.onStateChange?(.failed)
    }
  }

  private func requestLocation() {
    guard self.locationTimeout == nil else { return }

    self.locationTimeout = Task { [weak self] in
      do {
        try await Task.sleep(for: .seconds(15))
      } catch {
        return
      }
      guard let self, self.isActive else { return }
      self.cancelLocationRequest()
      self.reportLocationFailure()
    }
    self.onStateChange?(.locating)
    self.manager.requestLocation()
  }

  private func finishLocationRequest() -> Bool {
    guard let timeout = self.locationTimeout else { return false }
    self.locationTimeout = nil
    timeout.cancel()
    return true
  }

  private func cancelLocationRequest() {
    if self.finishLocationRequest() {
      self.manager.stopUpdatingLocation()
    }
  }

  private func reportLocationFailure(_ error: Error? = nil) {
    guard self.isActive else { return }

    let authorization = self.manager.authorizationStatus
    let errorCode = (error as? CLError)?.code
    if authorization == .denied || authorization == .restricted || errorCode == .denied {
      self.coordinate = nil
      self.onStateChange?(.denied)
    } else {
      self.onStateChange?(.failed)
    }
  }
}

extension PlanningLocationService: CLLocationManagerDelegate {
  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    self.refresh()
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    guard self.finishLocationRequest() else { return }

    guard let location = locations.last, location.horizontalAccuracy >= 0 else {
      self.reportLocationFailure()
      return
    }

    let coordinate = Coordinate(
      latitude: location.coordinate.latitude,
      longitude: location.coordinate.longitude
    )
    guard coordinate.isValid else {
      self.reportLocationFailure()
      return
    }

    self.coordinate = coordinate
    if self.isActive { self.onStateChange?(.available(coordinate)) }
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    guard self.finishLocationRequest() else { return }
    self.reportLocationFailure(error)
  }
}
