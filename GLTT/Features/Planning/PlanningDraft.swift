/// 탐색 조건, 관심 장소, 확정 장소를 일정 작성 화면 사이에서 전달하는 상태다.
nonisolated struct PlanningDraft: Sendable {
  static let availableRadiiMeters = [1_000, 5_000, 10_000, 15_000, 20_000]

  static let maximumLikesPerCategory = 3

  var origin: Coordinate?
  private(set) var radiusMeters: Int?
  private(set) var selectedCategories: [PlaceCategory] = []
  private(set) var likedPlacesByCategory: [PlaceCategory: [Place]] = [:]
  private(set) var selectedPlacesByCategory: [PlaceCategory: Place] = [:]

  var searchFilters: RouteSearchFilters? {
    guard let radiusMeters = self.radiusMeters,
          !self.selectedCategories.isEmpty
    else { return nil }
    return RouteSearchFilters(radiusMeters: radiusMeters, categories: self.selectedCategories)
  }

  /// 확정한 장소를 카테고리의 선택 순서대로 반환한다. 경로 설정에서 방문 순서를 정한다.
  var confirmedPlaces: [Place] {
    self.selectedCategories.compactMap { self.selectedPlacesByCategory[$0] }
  }

  /// 지원하는 반경만 반영한다. 범위 변경 시 현재 카테고리와 장소 선택은 유지한다.
  @discardableResult
  mutating func setRadius(_ radiusMeters: Int) -> Bool {
    guard Self.availableRadiiMeters.contains(radiusMeters) else { return false }
    self.radiusMeters = radiusMeters
    return true
  }

  /// 전달받은 카테고리의 순서를 유지하고, 제외된 카테고리의 Like와 확정 장소를 함께 제거한다.
  mutating func setCategories(_ categories: [PlaceCategory]) {
    var selected: Set<PlaceCategory> = []
    self.selectedCategories = categories.filter { selected.insert($0).inserted }
    self.likedPlacesByCategory = self.likedPlacesByCategory.filter { selected.contains($0.key) }
    self.selectedPlacesByCategory = self.selectedPlacesByCategory.filter {
      selected.contains($0.key)
    }
  }

  /// 선택한 카테고리에만 Like를 추가한다. 같은 장소 ID는 한 번, 카테고리당 최대 세 곳까지 허용한다.
  @discardableResult
  mutating func like(_ place: Place) -> Bool {
    let category = place.category
    let likes = self.likedPlacesByCategory[category] ?? []
    guard self.selectedCategories.contains(category),
          likes.count < Self.maximumLikesPerCategory,
          !likes.contains(where: { $0.id == place.id })
    else {
      return false
    }
    self.likedPlacesByCategory[category, default: []].append(place)
    return true
  }

  /// 다시 고르는 카테고리의 선택만 해제한다.
  mutating func clearSelections(in category: PlaceCategory) {
    self.likedPlacesByCategory[category] = nil
    self.selectedPlacesByCategory[category] = nil
  }

  /// Like 목록의 장소만 확정할 수 있다. 다시 선택하면 해당 카테고리의 확정 장소를 교체한다.
  @discardableResult
  mutating func selectPlace(_ place: Place) -> Bool {
    let likes = self.likedPlacesByCategory[place.category] ?? []
    guard let likedPlace = likes.first(where: { $0.id == place.id }) else { return false }
    self.selectedPlacesByCategory[place.category] = likedPlace
    return true
  }
}

