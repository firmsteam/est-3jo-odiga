/// 카테고리별로 아직 넘기지 않은 카드만 보관한다. Like 목록은 PlanningDraft에서 관리한다.
struct RecommendationDeck {
  enum EmptyState {
    case noPlaces
    case exhausted
    case maximumRadius
  }

  private let isMaximumRadius: Bool
  private let availableCategories: Set<PlaceCategory>
  private var queues: [PlaceCategory: ArraySlice<Place>] = [:]
  private(set) var category: PlaceCategory?

  var remainingPlaces: ArraySlice<Place> {
    guard let category = self.category else { return [] }
    return self.queues[category] ?? []
  }

  var emptyState: EmptyState? {
    guard self.remainingPlaces.isEmpty, let category = self.category else { return nil }
    if self.isMaximumRadius { return .maximumRadius }
    return self.availableCategories.contains(category) ? .exhausted : .noPlaces
  }

  init(places: [Place], draft: PlanningDraft) {
    self.isMaximumRadius = draft.radiusMeters == PlanningDraft.availableRadiiMeters.max()
    self.availableCategories = Set(places.map(\.category))
    for category in draft.selectedCategories {
      let liked = Set(draft.likedPlacesByCategory[category, default: []].map(\.id))
      self.queues[category] = places.filter {
        $0.category == category && !liked.contains($0.id)
      }[...]
    }
    self.category = draft.selectedCategories.first {
      self.canRecommend($0, draft: draft)
    } ?? draft.selectedCategories.first
  }

  mutating func select(_ category: PlaceCategory) {
    guard self.queues[category] != nil else { return }
    self.category = category
  }

  mutating func advance(afterLike: Bool, draft: PlanningDraft) {
    guard let category = self.category, !self.remainingPlaces.isEmpty else { return }
    self.queues[category]?.removeFirst()

    let categories = draft.selectedCategories
    guard afterLike,
          draft.likedPlacesByCategory[category]?.count == PlanningDraft.maximumLikesPerCategory,
          let index = categories.firstIndex(of: category)
    else {
      return
    }

    // 직접 전환으로 건너뛴 앞쪽 카테고리도 순서대로 확인한다.
    let others = categories.suffix(from: index + 1) + categories.prefix(index)
    if let next = others.first(where: { self.canRecommend($0, draft: draft) }) {
      self.category = next
    }
  }

  private func canRecommend(_ category: PlaceCategory, draft: PlanningDraft) -> Bool {
    let count = draft.likedPlacesByCategory[category]?.count ?? 0
    return count < PlanningDraft.maximumLikesPerCategory && self.queues[category]?.isEmpty == false
  }
}
