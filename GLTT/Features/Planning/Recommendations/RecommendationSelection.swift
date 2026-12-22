/// 장소 확정 화면에 전달할 때 카드 조회 후 도착한 영업시간을 Like 목록에도 반영한다.
extension PlanningDraft {
  var hasLikesInEveryCategory: Bool {
    !self.selectedCategories.isEmpty && self.selectedCategories.allSatisfy { category in
      self.likedPlacesByCategory[category]?.isEmpty == false
    }
  }

  func selectionDraft(hoursByID: [String: String]) -> PlanningDraft {
    var result = PlanningDraft()
    result.origin = self.origin
    if let radius = self.radiusMeters {
      result.setRadius(radius)
    }
    result.setCategories(self.selectedCategories)
    for category in self.selectedCategories {
      for place in self.likedPlacesByCategory[category, default: []] {
        let updated = Place(
          id: place.id,
          name: place.name,
          category: category,
          coordinate: place.coordinate,
          openingHours: place.openingHours ?? hoursByID[place.id],
          thumbnailURL: place.thumbnailURL
        )
        result.like(updated)
        if self.selectedPlacesByCategory[category]?.id == place.id {
          result.selectPlace(updated)
        }
      }
    }
    return result
  }
}
