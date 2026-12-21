import CoreLocation

/// 위치 권한을 확인하고 현재 위치를 받아 화면에 전달한다.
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
  private let usesContinuousUpdates: Bool
  private var coordinate: Coordinate?
  private var didRequestAuthorization = false
  private var locationTimeout: Task<Void, Never>?
  private var isActive = false
  private var isRequestingLocation = false

  init(usesContinuousUpdates: Bool = false) {
    self.usesContinuousUpdates = usesContinuousUpdates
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
    guard !self.isRequestingLocation else { return }
    self.isRequestingLocation = true

    self.locationTimeout = Task { [weak self] in
      do {
        try await Task.sleep(for: .seconds(15))
      } catch {
        return
      }
      guard let self, self.isActive else { return }
      self.locationTimeout = nil
      if !self.usesContinuousUpdates {
        self.cancelLocationRequest()
      }
      self.reportLocationFailure()
    }
    self.onStateChange?(.locating)
    if self.usesContinuousUpdates {
      self.manager.startUpdatingLocation()
    } else {
      self.manager.requestLocation()
    }
  }

  private func finishLocationRequest() -> Bool {
    guard self.isRequestingLocation else { return false }
    self.isRequestingLocation = false
    self.locationTimeout?.cancel()
    self.locationTimeout = nil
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
      self.cancelLocationRequest()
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
    guard self.isRequestingLocation else { return }
    guard let location = locations.last,
          location.horizontalAccuracy >= 0,
          CLLocationCoordinate2DIsValid(location.coordinate),
          !self.usesContinuousUpdates || abs(location.timestamp.timeIntervalSinceNow) <= 30
    else {
      if !self.usesContinuousUpdates {
        self.cancelLocationRequest()
        self.reportLocationFailure()
      }
      return
    }

    let coordinate = Coordinate(
      latitude: location.coordinate.latitude,
      longitude: location.coordinate.longitude
    )
    self.cancelLocationRequest()
    self.coordinate = coordinate
    self.onStateChange?(.available(coordinate))
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    guard self.isRequestingLocation else { return }
    if self.usesContinuousUpdates {
      if (error as? CLError)?.code == .locationUnknown { return }
    } else {
      self.cancelLocationRequest()
    }
    self.reportLocationFailure(error)
  }
}
