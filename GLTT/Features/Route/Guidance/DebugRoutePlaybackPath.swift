#if DEBUG
import CoreLocation
import MapKit

struct DebugRoutePlaybackPath {
  static let speedKilometersPerHour: Double = 60

  private struct Edge {
    let start: MKMapPoint
    let end: MKMapPoint
    let length: CLLocationDistance
    let endDistance: CLLocationDistance
  }

  private let edges: [Edge]
  private let boardingDistances: [CLLocationDistance]
  let length: CLLocationDistance

  init?(segment: RouteSegment, mode: TransportMode) {
    let sections: [(points: [Coordinate], startsWithBoarding: Bool)] = mode == .bus
      ? segment.steps.map { ($0.polyline, $0.transportMode == .bus) }
      : [(segment.polyline, false)]
    var edges: [Edge] = []
    var boardingDistances: [CLLocationDistance] = []
    var totalDistance: CLLocationDistance = 0

    for (polyline, startsWithBoarding) in sections {
      let sectionStart = totalDistance
      for (start, end) in zip(polyline, polyline.dropFirst()) {
        guard start.isValid, end.isValid else { continue }
        let startPoint = MKMapPoint(CLLocationCoordinate2D(
          latitude: start.latitude,
          longitude: start.longitude
        ))
        let endPoint = MKMapPoint(CLLocationCoordinate2D(
          latitude: end.latitude,
          longitude: end.longitude
        ))
        let distance = startPoint.distance(to: endPoint)
        guard distance.isFinite, distance > 0 else { continue }

        totalDistance += distance
        edges.append(Edge(
          start: startPoint,
          end: endPoint,
          length: distance,
          endDistance: totalDistance
        ))
      }
      if startsWithBoarding, totalDistance > sectionStart {
        boardingDistances.append(sectionStart)
      }
    }

    guard !edges.isEmpty else { return nil }
    self.edges = edges
    self.boardingDistances = boardingDistances
    self.length = totalDistance
  }

  func boardingDistance(after distance: CLLocationDistance) -> CLLocationDistance? {
    self.boardingDistances.first { $0 > distance }
  }

  func coordinate(at distance: CLLocationDistance) -> CLLocationCoordinate2D {
    let distance = min(max(0, distance), self.length)
    let index = self.edges.firstIndex { $0.endDistance > distance } ?? self.edges.count - 1
    let edge = self.edges[index]
    let fraction = 1 - (edge.endDistance - distance) / edge.length
    return MKMapPoint(
      x: edge.start.x + (edge.end.x - edge.start.x) * fraction,
      y: edge.start.y + (edge.end.y - edge.start.y) * fraction
    ).coordinate
  }
}
#endif

