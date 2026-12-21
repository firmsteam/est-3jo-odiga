import CoreData
import Foundation

/// Core Data에 최근 경로를 저장한다. 백그라운드 컨텍스트의 전용 대기열에서 작업을 순서대로 처리한다.
/// 여러 작업에서 공유할 수 있도록 컨텍스트 접근은 `perform` 안에서만 수행한다.
nonisolated final class CoreDataRecentRouteStore: RecentRouteStore, @unchecked Sendable {
  private static let maximumRecentRoutes = 10

  private let context: NSManagedObjectContext

  /// 영구 저장소를 로드한 컨테이너를 받아, 최근 경로용 컨텍스트를 한 번 생성한다.
  init(container: NSPersistentContainer) {
    self.context = container.newBackgroundContext()
  }

  func fetchRecentRoutes() async throws -> [SavedRoute] {
    try await self.context.perform {
      let request = Self.recentRoutesRequest()
      request.fetchLimit = Self.maximumRecentRoutes
      return try self.context.fetch(request).map(Self.savedRoute(from:))
    }
  }

  func save(_ route: SavedRoute) async throws -> SavedRoute {
    try await self.context.perform {
      let storedRoutes = try self.context.fetch(Self.recentRoutesRequest())
      // 동일 요청이 재시도돼도 기록을 중복 추가하지 않도록 저장 ID와 내용을 확인한다.
      if let existing = storedRoutes.first(where: { $0.id == route.id.uuidString }) {
        let savedRoute = try Self.savedRoute(from: existing)
        guard route == savedRoute else {
          throw RecentRouteStoreError.conflictingRouteID(route.id)
        }
        return savedRoute
      }

      self.insert(route)
      // 새 경로를 포함해 열 개를 남긴다. 추가와 오래된 경로 삭제를 함께 저장한다.
      for oldestRoute in storedRoutes.dropFirst(Self.maximumRecentRoutes - 1) {
        self.context.delete(oldestRoute)
      }
      try self.saveChanges()
      return route
    }
  }

  func deleteRoutes(ids: Set<UUID>) async throws {
    guard !ids.isEmpty else { return }

    try await self.context.perform {
      let request = NSFetchRequest<SavedRouteEntity>(entityName: "SavedRouteEntity")
      request.predicate = NSPredicate(format: "id IN %@", ids.map(\.uuidString))
      for route in try self.context.fetch(request) {
        self.context.delete(route)
      }
      try self.saveChanges()
    }
  }

  private static func recentRoutesRequest() -> NSFetchRequest<SavedRouteEntity> {
    let request = NSFetchRequest<SavedRouteEntity>(entityName: "SavedRouteEntity")
    // 생성 시각이 같은 경로도 조회나 삭제 때마다 순서가 같도록 ID를 보조 기준으로 쓴다.
    request.sortDescriptors = [
      NSSortDescriptor(keyPath: \SavedRouteEntity.createdAt, ascending: false),
      NSSortDescriptor(keyPath: \SavedRouteEntity.id, ascending: false),
    ]
    return request
  }

  private func insert(_ route: SavedRoute) {
    let entity = SavedRouteEntity(context: self.context)
    entity.id = route.id.uuidString
    entity.createdAt = route.createdAt
    entity.durationMinutes = Int64(route.plan.schedule.durationMinutes)
    entity.transportMode = route.plan.transportMode.rawValue
    if let filters = route.plan.searchFilters {
      entity.searchRadiusMeters = NSNumber(value: filters.radiusMeters)
      entity.searchCategories = filters.categories.map(\.rawValue).joined(separator: ",")
    }

    // 저장 경로에서 장소를 다시 조회할 필요가 없도록 방문지 정보와 순서를 함께 보존한다.
    for (index, place) in route.plan.stops.enumerated() {
      let stop = SavedRouteStopEntity(context: self.context)
      stop.position = Int32(index)
      stop.placeID = place.id
      stop.name = place.name
      stop.category = place.category.rawValue
      stop.latitude = place.coordinate.latitude
      stop.longitude = place.coordinate.longitude
      stop.openingHours = place.openingHours
      stop.thumbnailURL = place.thumbnailURL?.absoluteString
      stop.route = entity
    }
  }

  private static func savedRoute(from entity: SavedRouteEntity) throws -> SavedRoute {
    let invalidRoute = RecentRouteStoreError.invalidSavedRoute(entity.id)
    guard let id = UUID(uuidString: entity.id),
          let schedule = TripSchedule(durationMinutes: Int(entity.durationMinutes)),
          let transportMode = TransportMode(rawValue: entity.transportMode)
    else {
      throw invalidRoute
    }

    // Core Data 관계는 집합이므로 저장한 위치 번호로 방문 순서를 복원하고 누락을 검사한다.
    let orderedStops = entity.stops.sorted { $0.position < $1.position }
    let places = try orderedStops.enumerated().map { index, stop in
      guard index == Int(stop.position), let category = PlaceCategory(rawValue: stop.category)
      else {
        throw invalidRoute
      }
      return Place(
        id: stop.placeID,
        name: stop.name,
        category: category,
        coordinate: Coordinate(latitude: stop.latitude, longitude: stop.longitude),
        openingHours: stop.openingHours,
        thumbnailURL: stop.thumbnailURL.flatMap { URL(string: $0) }
      )
    }

    guard let plan = RoutePlan(
      schedule: schedule,
      transportMode: transportMode,
      stops: places,
      searchFilters: Self.searchFilters(from: entity)
    )
    else {
      throw invalidRoute
    }
    return SavedRoute(id: id, createdAt: entity.createdAt, plan: plan)
  }

  private static func searchFilters(from entity: SavedRouteEntity) -> RouteSearchFilters? {
    guard let radius = entity.searchRadiusMeters?.intValue,
          PlanningDraft.availableRadiiMeters.contains(radius),
          let rawCategories = entity.searchCategories?.split(separator: ",")
    else { return nil }

    let categories = rawCategories.compactMap { PlaceCategory(rawValue: String($0)) }
    guard !categories.isEmpty, categories.count == rawCategories.count else { return nil }
    return RouteSearchFilters(radiusMeters: radius, categories: categories)
  }

  private func saveChanges() throws {
    guard self.context.hasChanges else { return }
    do {
      try self.context.save()
    } catch {
      // 실패한 요청의 변경을 되돌려 다음 저장이나 조회에 섞이지 않게 한다.
      self.context.rollback()
      throw error
    }
  }
}

