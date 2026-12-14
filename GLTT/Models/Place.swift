import Foundation

/// 위치·장소·경로에서 공유하는 위도와 경도다. 단위는 도(°)다.
nonisolated struct Coordinate: Equatable, Sendable {
  let latitude: Double
  let longitude: Double

  var isValid: Bool {
    (-90...90).contains(self.latitude) && (-180...180).contains(self.longitude)
  }
}

/// 추천과 장소 확정에 사용하는 앱 카테고리다. 원시값은 저장소의 식별값이다.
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

/// 관광공사 장소 정보를 추천 화면과 저장 경로에서 함께 사용하는 모델이다.
nonisolated struct Place: Identifiable, Equatable, Sendable {
  /// 조회 조건이 달라져도 같은 장소를 식별하는 관광공사 장소 ID다.
  let id: String
  let name: String
  let category: PlaceCategory
  let coordinate: Coordinate

  /// 휴무일이나 라스트오더가 포함된 원문을 보존한다.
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
    // 저장 후 복원해도 같은 주소로 비교되도록 기준 주소가 있는 상대 URL을 정규화한다.
    self.thumbnailURL = thumbnailURL?.absoluteURL
  }
}

