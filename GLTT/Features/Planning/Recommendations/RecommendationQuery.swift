import Foundation

/// 공용 위치 조회 결과를 추천 화면용 장소로 변환한다.
nonisolated struct RecommendationQuery {
  let category: PlaceCategory
  let origin: Coordinate
  let radiusMeters: Int

  private var contentTypeID: String {
    switch self.category {
    case .restaurant, .cafe: "39"
    case .nature: "12"
    case .activity: "28"
    case .culture: "14"
    }
  }

  func fetch(using service: TourismPlaceService, page: Int) async throws -> TourismPlacePage {
    try await service.fetchNearbyPlaces(
      at: self.origin,
      radiusMeters: self.radiusMeters,
      page: page,
      regionCode: "50",
      contentTypeID: self.contentTypeID
    )
  }

  func place(from item: TourismPlace) -> Place? {
    let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard item.contentTypeID == self.contentTypeID,
          !item.id.isEmpty, !name.isEmpty, item.coordinate.isValid
    else {
      return nil
    }

    // 음식점 타입은 카페도 포함한다. 세부 분류 매핑 확정 전에는 상호로 구분한다.
    if self.category == .restaurant || self.category == .cafe {
      let keywords = ["카페", "까페", "커피", "찻집", "다방", "로스터리", "cafe", "coffee"]
      let isCafe = keywords.contains { name.localizedCaseInsensitiveContains($0) }
      guard isCafe == (self.category == .cafe) else { return nil }
    }
    if self.category == .nature,
       let code = item.classificationCode, !code.isEmpty, !code.hasPrefix("NA") {
      return nil
    }

    return Place(
      id: item.id,
      name: name,
      category: self.category,
      coordinate: item.coordinate,
      thumbnailURL: item.thumbnailURL
    )
  }
}
