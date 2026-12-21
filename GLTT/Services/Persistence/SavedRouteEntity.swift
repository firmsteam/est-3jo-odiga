import CoreData
import Foundation

/// 최근 경로 한 건의 일정 설정과 방문지 관계를 저장하는 Core Data 객체다.
@objc(SavedRouteEntity)
nonisolated final class SavedRouteEntity: NSManagedObject {
  @NSManaged var id: String
  @NSManaged var createdAt: Date
  @NSManaged var durationMinutes: Int64
  @NSManaged var transportMode: String
  @NSManaged var searchRadiusMeters: NSNumber?
  @NSManaged var searchCategories: String?
  @NSManaged var stops: Set<SavedRouteStopEntity>
}

/// 경로에 포함된 방문지의 정보와 저장 당시의 방문 순서를 보관한다.
@objc(SavedRouteStopEntity)
nonisolated final class SavedRouteStopEntity: NSManagedObject {
  /// 0부터 시작하는 방문 순서다.
  @NSManaged var position: Int32
  @NSManaged var placeID: String
  @NSManaged var name: String
  @NSManaged var category: String
  @NSManaged var latitude: Double
  @NSManaged var longitude: Double
  @NSManaged var openingHours: String?
  @NSManaged var thumbnailURL: String?

  /// 저장소가 각 방문지를 소유한 경로에 연결한다. 경로를 삭제하면 방문지도 함께 삭제된다.
  @NSManaged var route: SavedRouteEntity?
}

