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
      let storedRoutes = try self.fetchStoredRoutes()
      return try storedRoutes.prefix(Self.maximumRecentRoutes).map(Self.savedRoute(from:))
    }
  }

  func save(_ route: SavedRoute) async throws -> SavedRoute {
    try await self.context.perform {
      let storedRoutes = try self.fetchStoredRoutes()
      if let existing = storedRoutes.first(where: { $0.id == route.id }) {
        let savedRoute = try Self.savedRoute(from: existing)
        if route != savedRoute {
          self.write(route, to: existing, replacingStops: route.plan.stops != savedRoute.plan.stops)
          try self.saveChanges()
        }
        return route
      }

      let entity = SavedRouteEntity(context: self.context)
      self.write(route, to: entity, replacingStops: true)
      // 새 경로를 포함해 열 개를 남긴다. 추가와 오래된 경로 삭제를 함께 저장한다.
      for oldestRoute in storedRoutes.dropFirst(Self.maximumRecentRoutes - 1) {
        self.context.delete(oldestRoute)
      }
      try self.saveChanges()
      return route
    }
  }

  func deleteRoutes(ids: Set<SavedRoute.ID>) async throws {
    guard !ids.isEmpty else { return }

    try await self.context.perform {
      for route in try self.fetchStoredRoutes() where ids.contains(route.id) {
        self.context.delete(route)
      }
      try self.saveChanges()
    }
  }

  private func fetchStoredRoutes() throws -> [SavedRouteEntity] {
    let request = NSFetchRequest<SavedRouteEntity>(entityName: "SavedRouteEntity")
    // 생성 시각이 같은 경로도 조회나 삭제 때마다 순서가 같도록 ID를 보조 기준으로 쓴다.
    request.sortDescriptors = [
      NSSortDescriptor(keyPath: \SavedRouteEntity.createdAt, ascending: false),
      NSSortDescriptor(keyPath: \SavedRouteEntity.id, ascending: false),
    ]
    let storedRoutes = try self.context.fetch(request)
    guard storedRoutes.contains(where: { UUID(uuidString: $0.id) != nil }) else {
      return storedRoutes
    }

    // UUID로 저장된 기록을 새 ID로 변환하고, 같은 경로는 가장 최신 기록을 남긴다.
    let routeIDs = try storedRoutes.map { try Self.savedRoute(from: $0).id }
    var seenIDs: Set<SavedRoute.ID> = []
    for (entity, id) in zip(storedRoutes, routeIDs) {
      if !seenIDs.insert(id).inserted {
        self.context.delete(entity)
      } else if entity.id != id {
        entity.id = id
      }
    }
    try self.saveChanges()
    return try self.context.fetch(request)
  }

  private func write(_ route: SavedRoute, to entity: SavedRouteEntity, replacingStops: Bool) {
    entity.id = route.id
    entity.createdAt = route.createdAt
    entity.durationMinutes = Int64(route.plan.schedule.durationMinutes)
    entity.transportMode = route.plan.transportMode.rawValue
    let filters = route.plan.searchFilters
    entity.searchRadiusMeters = filters.map { NSNumber(value: $0.radiusMeters) }
    entity.searchCategories = filters?.categories.map(\.rawValue).joined(separator: ",")

    guard replacingStops else { return }
    for stop in entity.stops {
      self.context.delete(stop)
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
    guard let schedule = TripSchedule(durationMinutes: Int(entity.durationMinutes)),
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
    let route = SavedRoute(createdAt: entity.createdAt, plan: plan)
    guard entity.id == route.id || UUID(uuidString: entity.id) != nil else {
      throw invalidRoute
    }
    return route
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

