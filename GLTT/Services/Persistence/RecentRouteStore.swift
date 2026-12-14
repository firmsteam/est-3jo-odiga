import Foundation

nonisolated protocol RecentRouteStore {
  func fetchRecentRoutes() async throws -> [SavedRoute]
  func save(_ route: SavedRoute) async throws -> SavedRoute
  func deleteRoutes(ids: Set<UUID>) async throws
}

nonisolated enum RecentRouteStoreError: Error, Equatable {
  case conflictingRouteID(UUID)
  case invalidSavedRoute(String)
}

