import CryptoKit
import Foundation

/// 사용자가 이동과 방문에 쓸 수 있는 확정 시간을 담는다.
nonisolated struct TripSchedule: Equatable, Sendable {
  let durationMinutes: Int

  /// 일정 시간이 0 이하이면 생성에 실패한다.
  init?(durationMinutes: Int) {
    guard durationMinutes > 0 else { return nil }
    self.durationMinutes = durationMinutes
  }
}

/// 경로 조회 방식과 화면에 표시할 이동 수단을 결정한다.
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

nonisolated struct RouteSearchFilters: Equatable, Sendable {
  let radiusMeters: Int
  let categories: [PlaceCategory]
}

/// 경로 설정, 안내, 최근 경로 복원에서 공유하는 확정 일정이다.
nonisolated struct RoutePlan: Equatable, Sendable {
  let schedule: TripSchedule
  let transportMode: TransportMode
  let searchFilters: RouteSearchFilters?

  /// 배열의 순서가 실제 방문 순서다.
  let stops: [Place]

  /// 방문지가 없거나 좌표가 유효하지 않으면 생성에 실패한다.
  init?(
    schedule: TripSchedule,
    transportMode: TransportMode,
    stops: [Place],
    searchFilters: RouteSearchFilters? = nil
  ) {
    guard !stops.isEmpty, stops.allSatisfy({ $0.coordinate.isValid }) else { return nil }
    self.schedule = schedule
    self.transportMode = transportMode
    self.stops = stops
    self.searchFilters = searchFilters
  }
}

/// 확정 일정에 최근 경로의 식별자와 생성 시각을 붙인 값이다.
nonisolated struct SavedRoute: Identifiable, Equatable, Sendable {
  let id: String
  let createdAt: Date
  let plan: RoutePlan

  init(createdAt: Date = Date(), plan: RoutePlan) {
    let fields = [plan.transportMode.rawValue] + plan.stops.map {
      $0.name.precomposedStringWithCanonicalMapping
    }
    // 필드마다 UTF-8 길이를 붙여 이름에 구분 문자가 들어 있어도 경계를 구별한다.
    let key = fields.map { "\($0.utf8.count):\($0)" }.joined()
    self.id = SHA256.hash(data: Data(key.utf8))
      .map { String(format: "%02x", Int($0)) }
      .joined()
    self.createdAt = createdAt
    self.plan = plan
  }
}

