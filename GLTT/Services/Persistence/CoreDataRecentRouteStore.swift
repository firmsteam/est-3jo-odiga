import CoreData
import Foundation

// The store accesses its context only through the context's private queue.
nonisolated final class CoreDataRecentRouteStore: RecentRouteStore, @unchecked Sendable {
  private static let maximumRecentRoutes = 10

  private let context: NSManagedObjectContext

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
      if let existing = storedRoutes.first(where: { $0.id == route.id.uuidString }) {
        let savedRoute = try Self.savedRoute(from: existing)
        guard route == savedRoute else {
          throw RecentRouteStoreError.conflictingRouteID(route.id)
        }
        return savedRoute
      }

      self.insert(route)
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
    entity.scheduleKind = route.plan.schedule.kind.rawValue
    entity.durationMinutes = Int64(route.plan.schedule.durationMinutes)
    entity.transportMode = route.plan.transportMode.rawValue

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
          let kind = TripSchedule.Kind(rawValue: entity.scheduleKind),
          let schedule = TripSchedule(kind: kind, durationMinutes: Int(entity.durationMinutes)),
          let transportMode = TransportMode(rawValue: entity.transportMode)
    else {
      throw invalidRoute
    }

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

    guard let plan = RoutePlan(schedule: schedule, transportMode: transportMode, stops: places)
    else {
      throw invalidRoute
    }
    return SavedRoute(id: id, createdAt: entity.createdAt, plan: plan)
  }

  private func saveChanges() throws {
    guard self.context.hasChanges else { return }
    do {
      try self.context.save()
    } catch {
      self.context.rollback()
      throw error
    }
  }
}

