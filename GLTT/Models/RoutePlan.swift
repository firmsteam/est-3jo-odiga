import Foundation

nonisolated struct TripSchedule: Equatable, Sendable {
  enum Kind: String, Sendable {
    case fullDay
    case halfDay
    case custom
  }

  let kind: Kind
  let durationMinutes: Int

  init?(kind: Kind, durationMinutes: Int) {
    guard durationMinutes > 0 else { return nil }
    self.kind = kind
    self.durationMinutes = durationMinutes
  }
}

nonisolated enum TransportMode: String, CaseIterable, Sendable {
  case walking
  case bus
  case automobile

  var displayName: String {
    switch self {
    case .walking: "도보"
    case .bus: "버스"
    case .automobile: "자동차"
    }
  }
}

nonisolated struct RoutePlan: Equatable, Sendable {
  let schedule: TripSchedule
  let transportMode: TransportMode
  let stops: [Place]

  init?(schedule: TripSchedule, transportMode: TransportMode, stops: [Place]) {
    guard !stops.isEmpty, stops.allSatisfy({ $0.coordinate.isValid }) else { return nil }
    self.schedule = schedule
    self.transportMode = transportMode
    self.stops = stops
  }
}

nonisolated struct SavedRoute: Identifiable, Equatable, Sendable {
  let id: UUID
  let createdAt: Date
  let plan: RoutePlan

  init(id: UUID = UUID(), createdAt: Date = Date(), plan: RoutePlan) {
    self.id = id
    self.createdAt = createdAt
    self.plan = plan
  }
}

