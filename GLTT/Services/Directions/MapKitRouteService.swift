import CoreLocation
import Foundation
import MapKit

@MainActor
final class MapKitRouteService {
  private var activeDirections: MKDirections?

  func route(
    from origin: Coordinate,
    to destination: Coordinate,
    mode: TransportMode
  ) async throws -> RouteSegment? {
    try Task.checkCancellation()
    let request = MKDirections.Request()
    request.source = self.mapItem(at: origin)
    request.destination = self.mapItem(at: destination)
    switch mode {
    case .walking:
      request.transportType = .walking
    case .automobile:
      request.transportType = .automobile
    case .bus:
      return nil
    }

    self.cancel()
    let directions = MKDirections(request: request)
    self.activeDirections = directions
    defer {
      if self.activeDirections === directions {
        self.activeDirections = nil
      }
    }

    let response: MKDirections.Response
    do {
      response = try await directions.calculate()
    } catch let error as MKError where error.code == .directionsNotFound {
      try Task.checkCancellation()
      return nil
    }
    try Task.checkCancellation()
    guard let route = response.routes.first else { return nil }
    let pointCount = route.polyline.pointCount
    guard pointCount >= 2 else { return nil }

    var points = Array(repeating: CLLocationCoordinate2D(), count: pointCount)
    route.polyline.getCoordinates(&points, range: NSRange(location: 0, length: pointCount))

    let steps = route.steps.compactMap { step -> RouteStep? in
      let instruction = step.instructions.trimmingCharacters(in: .whitespacesAndNewlines)
      guard step.distance > 0 || !instruction.isEmpty else { return nil }
      return RouteStep(
        transportMode: mode,
        distanceMeters: step.distance,
        expectedTravelTime: nil,
        instruction: instruction.isEmpty ? nil : instruction,
        busRide: nil
      )
    }
    return RouteSegment(
      distanceMeters: route.distance,
      expectedTravelTime: route.expectedTravelTime,
      polyline: points.map { Coordinate(latitude: $0.latitude, longitude: $0.longitude) },
      steps: steps
    )
  }

  func cancel() {
    self.activeDirections?.cancel()
    self.activeDirections = nil
  }

  private func mapItem(at coordinate: Coordinate) -> MKMapItem {
    let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
    return MKMapItem(location: location, address: nil)
  }
}

