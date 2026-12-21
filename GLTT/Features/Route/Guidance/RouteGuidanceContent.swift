import Foundation

nonisolated struct RouteGuidanceRequest: Sendable {
  let transportMode: TransportMode
  let stops: [Place]
  let origin: Coordinate?
}

struct RouteGuidanceContent {
  struct Leg {
    let destination: Place
    let transportMode: TransportMode
    let segment: RouteSegment?
  }

  let transportMode: TransportMode
  var arrivalDate: Date?
  var legs: [Leg]
  var nextStopIndex = 0
  var originName = "시작 위치"

  var nextLeg: Leg? { self.legs.dropFirst(self.nextStopIndex).first }

  var isComplete: Bool { !self.legs.isEmpty && self.nextLeg == nil }

  nonisolated static func durationText(_ seconds: TimeInterval) -> String {
    let minutes = Int((seconds / 60).rounded(.up))
    if minutes >= 60 {
      return "\(minutes / 60)시간 \(minutes % 60)분"
    }
    return "\(minutes)분"
  }

  static func distanceText(_ meters: Double) -> String {
    if meters >= 1_000 {
      let kilometers = (meters / 1_000).formatted(.number.precision(.fractionLength(0...1)))
      return "\(kilometers)km"
    }
    return "\(meters.formatted(.number.precision(.fractionLength(0))))m"
  }
}

