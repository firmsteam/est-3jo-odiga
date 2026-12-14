import CoreData
import Foundation

@objc(SavedRouteEntity)
nonisolated final class SavedRouteEntity: NSManagedObject {
  @NSManaged var id: String
  @NSManaged var createdAt: Date
  @NSManaged var scheduleKind: String
  @NSManaged var durationMinutes: Int64
  @NSManaged var transportMode: String
  @NSManaged var stops: Set<SavedRouteStopEntity>
}

@objc(SavedRouteStopEntity)
nonisolated final class SavedRouteStopEntity: NSManagedObject {
  @NSManaged var position: Int32
  @NSManaged var placeID: String
  @NSManaged var name: String
  @NSManaged var category: String
  @NSManaged var latitude: Double
  @NSManaged var longitude: Double
  @NSManaged var openingHours: String?
  @NSManaged var thumbnailURL: String?
  @NSManaged var route: SavedRouteEntity?
}

