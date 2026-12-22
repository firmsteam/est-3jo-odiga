import Foundation

/// 화면이 Core Data 객체를 직접 다루지 않고 최근 경로를 읽고 변경하는 인터페이스다.
nonisolated protocol RecentRouteStore {
  /// 최근 경로를 생성일 기준 최신순으로 최대 10개 반환한다.
  func fetchRecentRoutes() async throws -> [SavedRoute]

  /// 이동 수단과 순서가 같은 장소 이름 목록은 한 건으로 유지하고 최근 저장 내용으로 갱신한다.
  func save(_ route: SavedRoute) async throws -> SavedRoute

  /// 지정한 ID의 경로를 삭제한다. 이미 삭제된 ID는 건너뛴다.
  func deleteRoutes(ids: Set<SavedRoute.ID>) async throws
}

nonisolated enum RecentRouteStoreError: Error, Equatable {
  /// 저장한 속성이나 방문 순서로 유효한 경로를 복원할 수 없다.
  case invalidSavedRoute(String)
}

