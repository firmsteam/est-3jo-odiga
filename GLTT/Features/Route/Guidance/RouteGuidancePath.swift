import CoreLocation
import MapKit

struct RouteGuidancePath {
  private struct Edge {
    let start: MKMapPoint
    let end: MKMapPoint
    let length: CLLocationDistance
    let endDistance: CLLocationDistance

    var startDistance: CLLocationDistance { self.endDistance - self.length }

    func point(at fraction: Double) -> MKMapPoint {
      MKMapPoint(
        x: self.start.x + (self.end.x - self.start.x) * fraction,
        y: self.start.y + (self.end.y - self.start.y) * fraction
      )
    }
  }

  struct Section {
    let polyline: MKPolyline
    let transportMode: TransportMode
    fileprivate let startDistance: CLLocationDistance
    fileprivate let endDistance: CLLocationDistance

    func strokeStart(at distance: CLLocationDistance) -> CGFloat {
      let fraction = (distance - self.startDistance) / (self.endDistance - self.startDistance)
      return CGFloat(min(max(0, fraction), 1))
    }

    func remainingPoints(from fraction: CGFloat) -> [MKMapPoint] {
      let points = UnsafeBufferPointer(
        start: self.polyline.points(),
        count: self.polyline.pointCount
      )
      if fraction == 0 { return Array(points) }
      if fraction == 1 { return [] }

      var distance = Double(fraction) * (self.endDistance - self.startDistance)
      for index in points.indices.dropFirst() {
        let start = points[index - 1]
        let end = points[index]
        let length = start.distance(to: end)
        guard length.isFinite, length > 0 else { continue }
        if distance < length {
          let ratio = distance / length
          let first = MKMapPoint(
            x: start.x + (end.x - start.x) * ratio,
            y: start.y + (end.y - start.y) * ratio
          )
          return [first] + points[index...]
        }
        distance -= length
      }
      return []
    }
  }

  let sections: [Section]
  let length: CLLocationDistance
  private let edges: [Edge]
  private let boardingStops: [(location: Coordinate, distance: CLLocationDistance)]

  init?(segment: RouteSegment, mode: TransportMode) {
    let lines = mode == .bus
      ? segment.steps.map { ($0.polyline, $0.transportMode) }
      : [(segment.polyline, mode)]
    var sections: [Section] = []
    var edges: [Edge] = []
    var boardingStops: [(location: Coordinate, distance: CLLocationDistance)] = []
    var totalDistance: CLLocationDistance = 0

    for (coordinates, transportMode) in lines {
      let sectionStart = totalDistance
      let coordinates = coordinates.filter(\.isValid)
      if transportMode == .bus, let location = coordinates.first {
        boardingStops.append((location: location, distance: sectionStart))
      }
      let points = coordinates.map {
        MKMapPoint(CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude))
      }
      for (start, end) in zip(points, points.dropFirst()) {
        let distance = start.distance(to: end)
        guard distance.isFinite, distance > 0 else { continue }

        totalDistance += distance
        edges.append(Edge(start: start, end: end, length: distance, endDistance: totalDistance))
      }
      guard totalDistance > sectionStart else { continue }
      sections.append(Section(
        polyline: MKPolyline(points: points, count: points.count),
        transportMode: transportMode,
        startDistance: sectionStart,
        endDistance: totalDistance
      ))
    }

    guard !edges.isEmpty else { return nil }
    self.sections = sections
    self.edges = edges
    self.boardingStops = boardingStops
    self.length = totalDistance
  }

  func nextBoardingStop(at distance: CLLocationDistance) -> Coordinate? {
    self.boardingStops.first { $0.distance >= distance }?.location
  }

  func distance(
    near coordinate: CLLocationCoordinate2D,
    within searchRange: ClosedRange<CLLocationDistance>,
    tolerance: CLLocationDistance
  ) -> CLLocationDistance? {
    let point = MKMapPoint(coordinate)
    let scale = MKMapPointsPerMeterAtLatitude(coordinate.latitude)
    let maxOffset = tolerance * scale
    var bestOffsetSquared = maxOffset * maxOffset
    var bestDistance: CLLocationDistance?

    // 가장 가까운 점을 찾되, 경로가 겹치면 진행 순서상 먼저 오는 점을 택한다.
    for edge in self.edges {
      if edge.endDistance < searchRange.lowerBound { continue }
      if edge.startDistance > searchRange.upperBound { break }

      let dx = edge.end.x - edge.start.x
      let dy = edge.end.y - edge.start.y
      let projection = ((point.x - edge.start.x) * dx + (point.y - edge.start.y) * dy)
        / (dx * dx + dy * dy)
      let fraction = min(max(0, projection), 1)
      let distance = edge.startDistance + fraction * edge.length
      guard searchRange.contains(distance) else { continue }

      let nearest = edge.point(at: fraction)
      let offsetX = point.x - nearest.x
      let offsetY = point.y - nearest.y
      let offsetSquared = offsetX * offsetX + offsetY * offsetY
      if offsetSquared < bestOffsetSquared {
        bestOffsetSquared = offsetSquared
        bestDistance = distance
      }
    }
    return bestDistance
  }

  #if DEBUG
  static let speedKilometersPerHour: Double = 60

  func boardingDistance(after distance: CLLocationDistance) -> CLLocationDistance? {
    self.sections.first { $0.transportMode == .bus && $0.startDistance > distance }?.startDistance
  }

  func coordinate(at distance: CLLocationDistance) -> CLLocationCoordinate2D {
    let distance = min(max(0, distance), self.length)
    let index = self.edges.firstIndex { $0.endDistance > distance } ?? self.edges.count - 1
    let edge = self.edges[index]
    let fraction = (distance - edge.startDistance) / edge.length
    return edge.point(at: fraction).coordinate
  }
  #endif
}

