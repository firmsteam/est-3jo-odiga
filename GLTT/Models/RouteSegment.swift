import Foundation

nonisolated struct RouteSegment: Equatable, Sendable {
  let distanceMeters: Double
  let expectedTravelTime: TimeInterval
  let polyline: [Coordinate]
  let steps: [RouteStep]
}

nonisolated struct RouteStep: Equatable, Sendable {
  struct BusRide: Equatable, Sendable {
    let lineNumber: String
    let lineType: String?
    let stops: [String]
  }

  let transportMode: TransportMode
  let distanceMeters: Double
  let expectedTravelTime: TimeInterval
  let instruction: String?
  let busRide: BusRide?
}

