import Foundation

/// 화면이 Core Data 객체를 직접 다루지 않고 최근 경로를 읽고 변경하는 인터페이스다.
nonisolated protocol RecentRouteStore {
  /// 최근 경로를 생성일 기준 최신순으로 최대 10개 반환한다.
  func fetchRecentRoutes() async throws -> [SavedRoute]

  /// 최근 경로를 기록한다. 같은 값의 재시도는 기존 저장 결과를 반환한다.
  func save(_ route: SavedRoute) async throws -> SavedRoute

  /// 지정한 ID의 경로를 삭제한다. 이미 삭제된 ID는 건너뛴다.
  func deleteRoutes(ids: Set<UUID>) async throws
}

nonisolated enum RecentRouteStoreError: Error, Equatable {
  /// 이미 사용한 저장 ID에 다른 경로 정보가 들어왔다.
  case conflictingRouteID(UUID)

  /// 저장한 속성이나 방문 순서로 유효한 경로를 복원할 수 없다.
  case invalidSavedRoute(String)
}

