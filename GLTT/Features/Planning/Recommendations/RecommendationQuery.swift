import Foundation

/// 공용 위치 조회 결과를 추천 화면용 장소로 변환한다.
nonisolated struct RecommendationQuery {
  let category: PlaceCategory
  let origin: Coordinate
  let radiusMeters: Int

  func fetch(using service: TourismPlaceService, page: Int) async throws -> TourismPlacePage {
    try await service.fetchNearbyPlaces(
      at: self.origin,
      radiusMeters: self.radiusMeters,
      page: page,
      regionCode: "50",
      contentTypeID: self.category.tourismTypeID
    )
  }

  func place(from item: TourismPlace, classifications: [String: String] = [:]) -> Place? {
    let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let thumbnailURL = item.thumbnailURL, thumbnailURL.host?.isEmpty == false,
          item.contentTypeID == self.category.tourismTypeID,
          !item.id.isEmpty, !name.isEmpty, item.coordinate.isValid
    else {
      return nil
    }

    // 분류표가 없거나 코드가 누락된 경우에만 상호를 사용한다.
    if self.category == .restaurant || self.category == .cafe {
      let label = item.classificationCode.flatMap { classifications[$0] }
      let source = label ?? name
      let keywords = [
        "카페", "까페", "커피", "찻집", "다방", "로스터리", "cafe", "coffee", "전통차", "티하우스"
      ]
      let isCafe = keywords.contains { source.localizedCaseInsensitiveContains($0) }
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
      thumbnailURL: thumbnailURL
    )
  }
}

extension PlaceCategory {
  nonisolated var tourismTypeID: String {
    switch self {
    case .restaurant, .cafe: "39"
    case .nature: "12"
    case .activity: "28"
    case .culture: "14"
    }
  }
}
