import Foundation

/// 제주 현지 시각에 맞춰 같은 카테고리 안에서 먼저 보여 줄 후보를 정한다.
nonisolated enum RecommendationTimeSlot {
  case morning
  case lunch
  case afternoon
  case evening
  case night

  init(at date: Date) {
    switch RecommendationHours.calendar.component(.hour, from: date) {
    case 6..<10: self = .morning
    case 10..<14: self = .lunch
    case 14..<17: self = .afternoon
    case 17..<20: self = .evening
    default: self = .night
    }
  }

  private func keywords(for category: PlaceCategory) -> [String] {
    switch (self, category) {
    case (.morning, .restaurant):
      return ["아침", "조식", "해장국", "국밥", "브런치", "전복죽", "모닝"]
    case (.morning, .cafe):
      return ["브런치", "베이커리", "빵집", "모닝", "샌드위치", "베이글"]
    case (.morning, .nature), (.morning, .activity):
      return ["산책", "숲길", "둘레길", "올레길", "수목원", "오름"]
    case (.lunch, .restaurant):
      return ["점심", "런치", "정식", "국수", "백반", "비빔밥", "덮밥"]
    case (.lunch, .nature), (.lunch, .culture):
      return ["폭포", "해변", "해수욕장", "공원", "관광", "박물관", "유적"]
    case (.afternoon, .cafe):
      return ["디저트", "케이크", "빙수", "티하우스", "찻집", "아이스크림"]
    case (.afternoon, .culture), (.afternoon, .activity):
      return ["체험", "공방", "전시", "미술관", "카트", "서핑", "승마", "카약"]
    case (.evening, .restaurant):
      return ["저녁", "디너", "흑돼지", "구이", "횟집", "갈비", "바비큐", "고깃집"]
    case (.evening, _):
      return ["일몰", "석양", "노을", "낙조"]
    case (.night, _):
      return ["야경", "야간", "심야", "야시장", "별빛", "야식", "24시"]
    default:
      return []
    }
  }

  /// 먼저 섞은 순서를 각 그룹 안에서 유지하고, 단서가 없는 장소도 남긴다.
  func prioritized(
    _ places: ArraySlice<Place>,
    hoursByID: [String: String],
    at date: Date
  ) -> [Place] {
    var preferred: [Place] = []
    var others: [Place] = []
    for place in places {
      let hours = place.openingHours ?? hoursByID[place.id]
      let matches = self.keywords(for: place.category).contains { place.name.contains($0) }
      if matches || (self == .night && RecommendationHours.isOpen(hours, at: date) == true) {
        preferred.append(place)
      } else {
        others.append(place)
      }
    }
    return preferred + others
  }
}
