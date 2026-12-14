import Foundation

nonisolated struct Coordinate: Equatable, Sendable {
  let latitude: Double
  let longitude: Double

  var isValid: Bool {
    (-90...90).contains(self.latitude) && (-180...180).contains(self.longitude)
  }
}

nonisolated enum PlaceCategory: String, CaseIterable, Sendable {
  case restaurant
  case cafe
  case nature
  case activity
  case culture

  var displayName: String {
    switch self {
    case .restaurant: "맛집"
    case .cafe: "카페"
    case .nature: "자연·힐링"
    case .activity: "액티비티"
    case .culture: "체험·문화"
    }
  }
}

nonisolated struct Place: Identifiable, Equatable, Sendable {
  let id: String
  let name: String
  let category: PlaceCategory
  let coordinate: Coordinate
  let openingHours: String?
  let thumbnailURL: URL?

  init(
    id: String,
    name: String,
    category: PlaceCategory,
    coordinate: Coordinate,
    openingHours: String? = nil,
    thumbnailURL: URL? = nil
  ) {
    self.id = id
    self.name = name
    self.category = category
    self.coordinate = coordinate
    self.openingHours = openingHours
    self.thumbnailURL = thumbnailURL?.absoluteURL
  }
}

