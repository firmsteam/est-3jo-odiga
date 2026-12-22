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

extension MapKitRouteService {
  func resolvingTransitWalkingPaths(
    in segment: RouteSegment,
    from origin: Coordinate,
    to destination: Coordinate
  ) async throws -> RouteSegment {
    var steps: [RouteStep] = []

    if let first = segment.steps.first,
       first.transportMode == .bus,
       let walk = try await self.walkingStep(from: origin, to: first.polyline.first) {
      steps.append(walk)
    }

    for (index, step) in segment.steps.enumerated() {
      var resolvedStep = step
      if step.transportMode == .walking {
        // 출발지, 목적지, 카카오맵 버스 구간의 승하차 좌표를 우선 사용한다.
        let start = index == 0 ? origin : segment.steps[index - 1].polyline.last
        let end = index == segment.steps.count - 1
          ? destination
          : segment.steps[index + 1].polyline.first
        if let walk = try await self.walkingStep(
          from: start ?? step.polyline.first,
          to: end ?? step.polyline.last
        ) {
          resolvedStep.polyline = walk.polyline
        }
      }
      steps.append(resolvedStep)
    }

    if let last = segment.steps.last,
       last.transportMode == .bus,
       let walk = try await self.walkingStep(from: last.polyline.last, to: destination) {
      steps.append(walk)
    }

    return RouteSegment(
      distanceMeters: segment.distanceMeters,
      expectedTravelTime: segment.expectedTravelTime,
      polyline: steps.flatMap(\.polyline),
      steps: steps
    )
  }

  private func walkingStep(from start: Coordinate?, to end: Coordinate?) async throws -> RouteStep? {
    try Task.checkCancellation()
    guard let start, let end, start.isValid, end.isValid, start != end else { return nil }

    do {
      guard let route = try await self.route(from: start, to: end, mode: .walking)
      else { return nil }
      let points = route.polyline.filter(\.isValid)
      guard let first = points.first, points.dropFirst().contains(where: { $0 != first })
      else { return nil }

      return RouteStep(
        transportMode: .walking,
        distanceMeters: route.distanceMeters,
        expectedTravelTime: route.expectedTravelTime,
        instruction: nil,
        busRide: nil,
        polyline: points
      )
    } catch {
      try Task.checkCancellation()
      return nil
    }
  }
}

