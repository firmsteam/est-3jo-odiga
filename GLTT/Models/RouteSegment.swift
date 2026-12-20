import Foundation

/// 두 지점 사이의 경로 조회 결과다. 거리는 미터, 예상 소요 시간은 초 단위다.
nonisolated struct RouteSegment: Equatable, Sendable {
  let distanceMeters: Double
  let expectedTravelTime: TimeInterval

  /// 지도에 경로선을 그릴 때 연결할 좌표를 이동 순서대로 담는다.
  let polyline: [Coordinate]
  let steps: [RouteStep]
}

/// 경로 타임라인의 한 이동 단계다. 버스 경로에도 정류장까지 걷는 단계가 포함될 수 있다.
nonisolated struct RouteStep: Equatable, Sendable {
  /// 한 번의 버스 탑승에 해당하는 노선과 순서대로 나열한 정류장 이름이다.
  struct BusRide: Equatable, Sendable {
    let lineNumber: String
    let lineType: String?
    let stops: [String]
  }

  let transportMode: TransportMode
  let distanceMeters: Double
  /// 제공자가 이동 단계의 소요 시간을 제공한 경우에만 사용한다.
  let expectedTravelTime: TimeInterval?
  let instruction: String?
  let busRide: BusRide?

  /// 버스 경로는 도보와 탑승 구간의 좌표를 각각 표시한다.
  var polyline: [Coordinate] = []

  /// 도보 구간의 출발 및 도착 정류장이다.
  var walkingStops: [String] = []
}

