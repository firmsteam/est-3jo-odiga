import Foundation

/// 카테고리별로 아직 넘기지 않은 카드만 보관한다. Like 목록은 PlanningDraft에서 관리한다.
struct RecommendationDeck {
  enum EmptyState {
    case outsideHours
    case noPlaces
    case exhausted
    case maximumRadius
  }

  private var checkedIDs: Set<String> = []
  private var deferredPlaces: [PlaceCategory: [Place]] = [:]
  private var swipedCategories: Set<PlaceCategory> = []
  private let isMaximumRadius: Bool
  private var seenIDs: [PlaceCategory: Set<String>] = [:]
  private var pages: [PlaceCategory: Int] = [:]
  private var queues: [PlaceCategory: ArraySlice<Place>] = [:]
  private(set) var category: PlaceCategory?

  var remainingPlaces: ArraySlice<Place> {
    guard let category = self.category else { return [] }
    return self.queues[category] ?? []
  }

  var readyPlaces: ArraySlice<Place> {
    self.remainingPlaces.prefix { self.checkedIDs.contains($0.id) }
  }

  func uncheckedPlaces(limit: Int) -> [Place] {
    self.remainingPlaces.prefix(limit).filter { !self.checkedIDs.contains($0.id) }
  }

  mutating func markChecked(_ places: [Place]) {
    self.checkedIDs.formUnion(places.map(\.id))
  }

  mutating func removeClosedPlaces(hoursByID: [String: String], at date: Date = Date()) {
    guard let category = self.category else { return }
    let closed = self.readyPlaces.filter { place in
      RecommendationHours.isClosed(place.openingHours ?? hoursByID[place.id], at: date)
    }
    guard !closed.isEmpty else { return }
    self.deferredPlaces[category, default: []].append(contentsOf: closed)
    let ids = Set(closed.map(\.id))
    self.queues[category]?.removeAll { ids.contains($0.id) }
  }

  /// 영업시간으로 제외했던 후보만 다시 확인해 넘긴 카드가 되살아나지 않도록 한다.
  @discardableResult
  mutating func restoreOpenPlaces(hoursByID: [String: String], at date: Date = Date()) -> Bool {
    guard let category = self.category, let deferred = self.deferredPlaces[category] else {
      return false
    }
    let reopened = deferred.filter { place in
      !RecommendationHours.isClosed(place.openingHours ?? hoursByID[place.id], at: date)
    }
    guard !reopened.isEmpty else { return false }
    let ids = Set(reopened.map(\.id))
    self.deferredPlaces[category]?.removeAll { ids.contains($0.id) }
    self.queues[category]?.append(contentsOf: reopened)
    return true
  }

  var nextPage: Int? {
    guard let category = self.category, self.remainingPlaces.isEmpty else { return nil }
    return self.pages[category]
  }

  var emptyState: EmptyState? {
    guard self.nextPage == nil, self.remainingPlaces.isEmpty, let category = self.category else {
      return nil
    }
    if self.deferredPlaces[category]?.isEmpty == false,
       !self.swipedCategories.contains(category) {
      return .outsideHours
    }
    if self.isMaximumRadius { return .maximumRadius }
    return self.seenIDs[category]?.isEmpty == false ? .exhausted : .noPlaces
  }

  init(draft: PlanningDraft) {
    self.isMaximumRadius = draft.radiusMeters == PlanningDraft.availableRadiiMeters.max()
    for category in draft.selectedCategories {
      self.pages[category] = 1
      self.queues[category] = []
    }
    self.category = draft.selectedCategories.first {
      self.canRecommend($0, draft: draft)
    } ?? draft.selectedCategories.first
  }

  /// 한 페이지를 모두 소비한 뒤에만 다음 페이지를 조회한다.
  mutating func receive(
    _ places: [Place],
    for category: PlaceCategory,
    nextPage: Int?,
    draft: PlanningDraft
  ) {
    guard category == self.category else { return }
    self.pages[category] = nextPage
    let liked = Set(draft.likedPlacesByCategory[category, default: []].map(\.id))
    var candidates: [Place] = []
    for place in places where place.category == category {
      if self.seenIDs[category, default: []].insert(place.id).inserted,
         !liked.contains(place.id) {
        candidates.append(place)
      }
    }
    self.queues[category] = candidates.shuffled()[...]
  }

  mutating func select(_ category: PlaceCategory) {
    guard self.queues[category] != nil else { return }
    self.category = category
  }

  mutating func advance(afterLike: Bool, draft: PlanningDraft) {
    guard let category = self.category, !self.remainingPlaces.isEmpty else { return }
    self.swipedCategories.insert(category)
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
    let hasMore = self.pages[category] != nil || self.queues[category]?.isEmpty == false
    return count < PlanningDraft.maximumLikesPerCategory && hasMore
  }
}
