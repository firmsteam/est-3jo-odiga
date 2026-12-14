nonisolated struct PlanningDraft: Sendable {
  static let availableRadiiMeters = [1_000, 3_000, 5_000, 10_000, 20_000]

  private static let maximumLikesPerCategory = 3

  var origin: Coordinate?
  private(set) var radiusMeters: Int?
  private(set) var selectedCategories: [PlaceCategory] = []
  private(set) var likedPlacesByCategory: [PlaceCategory: [Place]] = [:]
  private(set) var selectedPlacesByCategory: [PlaceCategory: Place] = [:]

  var confirmedPlaces: [Place] {
    self.selectedCategories.compactMap { self.selectedPlacesByCategory[$0] }
  }

  @discardableResult
  mutating func setRadius(_ radiusMeters: Int) -> Bool {
    guard Self.availableRadiiMeters.contains(radiusMeters) else { return false }
    self.radiusMeters = radiusMeters
    return true
  }

  mutating func setCategories(_ categories: [PlaceCategory]) {
    var selected: Set<PlaceCategory> = []
    self.selectedCategories = categories.filter { selected.insert($0).inserted }
    self.likedPlacesByCategory = self.likedPlacesByCategory.filter { selected.contains($0.key) }
    self.selectedPlacesByCategory = self.selectedPlacesByCategory.filter {
      selected.contains($0.key)
    }
  }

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

  @discardableResult
  mutating func selectPlace(_ place: Place) -> Bool {
    let likes = self.likedPlacesByCategory[place.category] ?? []
    guard let likedPlace = likes.first(where: { $0.id == place.id }) else { return false }
    self.selectedPlacesByCategory[place.category] = likedPlace
    return true
  }
}

