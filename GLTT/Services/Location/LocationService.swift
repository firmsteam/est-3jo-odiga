import CoreLocation

enum LocationServiceError: Error, Equatable {
  case authorizationDenied
  case authorizationRestricted
  case locationServicesDisabled
  case requestInProgress
  case invalidCoordinate
}

@MainActor
protocol LocationProviding: AnyObject {
  var authorizationStatus: CLAuthorizationStatus { get }

  func requestCurrentCoordinate() async throws -> Coordinate
}

/// 위치 권한 확인과 현재 좌표의 단일 조회를 제공한다.
@MainActor
final class LocationService: NSObject {
  private let manager: CLLocationManager
  private var coordinateContinuation: CheckedContinuation<Coordinate, Error>?

  override init() {
    self.manager = CLLocationManager()
    super.init()
    self.manager.delegate = self
    self.manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
  }

  deinit {
    self.coordinateContinuation?.resume(throwing: CancellationError())
  }

  private func requestLocationForCurrentAuthorization() {
    guard CLLocationManager.locationServicesEnabled() else {
      self.finish(with: .failure(LocationServiceError.locationServicesDisabled))
      return
    }

    switch self.manager.authorizationStatus {
    case .authorizedAlways, .authorizedWhenInUse:
      self.manager.requestLocation()
    case .notDetermined:
      self.manager.requestWhenInUseAuthorization()
    case .denied:
      self.finish(with: .failure(LocationServiceError.authorizationDenied))
    case .restricted:
      self.finish(with: .failure(LocationServiceError.authorizationRestricted))
    @unknown default:
      self.finish(with: .failure(LocationServiceError.authorizationRestricted))
    }
  }

  private func finish(with result: Result<Coordinate, Error>) {
    guard let continuation = self.coordinateContinuation else { return }
    self.coordinateContinuation = nil
    continuation.resume(with: result)
  }
}

// MARK: - LocationProviding

extension LocationService: LocationProviding {
  var authorizationStatus: CLAuthorizationStatus {
    self.manager.authorizationStatus
  }

  func requestCurrentCoordinate() async throws -> Coordinate {
    guard self.coordinateContinuation == nil else {
      throw LocationServiceError.requestInProgress
    }

    return try await withCheckedThrowingContinuation { continuation in
      self.coordinateContinuation = continuation
      self.requestLocationForCurrentAuthorization()
    }
  }
}

// MARK: - CLLocationManagerDelegate

extension LocationService: CLLocationManagerDelegate {
  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    guard self.coordinateContinuation != nil,
          manager.authorizationStatus != .notDetermined
    else {
      return
    }
    self.requestLocationForCurrentAuthorization()
  }

  func locationManager(
    _ manager: CLLocationManager,
    didUpdateLocations locations: [CLLocation]
  ) {
    guard let location = locations.last else {
      self.finish(with: .failure(LocationServiceError.invalidCoordinate))
      return
    }

    let coordinate = Coordinate(
      latitude: location.coordinate.latitude,
      longitude: location.coordinate.longitude
    )
    guard coordinate.isValid else {
      self.finish(with: .failure(LocationServiceError.invalidCoordinate))
      return
    }
    self.finish(with: .success(coordinate))
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    self.finish(with: .failure(error))
  }
}
