import UIKit

/// 카테고리별로 아직 넘기지 않은 카드만 보관한다. Like 목록은 PlanningDraft에서 관리한다.
struct RecommendationDeck {
  enum EmptyState {
    case completed
    case outsideHours
    case noPlaces
    case exhausted
    case maximumRadius
  }

  private(set) var images: [String: UIImage] = [:]
  private var deferredPlaces: [PlaceCategory: [Place]] = [:]
  private var swipedCategories: Set<PlaceCategory> = []
  private let isMaximumRadius: Bool
  private var seenIDs: [PlaceCategory: Set<String>] = [:]
  private var timeSlots: [PlaceCategory: RecommendationTimeSlot] = [:]
  private var pages: [PlaceCategory: Int] = [:]
  private var queues: [PlaceCategory: ArraySlice<Place>] = [:]
  private(set) var category: PlaceCategory?

  var remainingPlaces: ArraySlice<Place> {
    guard let category = self.category else { return [] }
    return self.queues[category] ?? []
  }

  var readyPlaces: ArraySlice<Place> {
    self.remainingPlaces.prefix { self.images[$0.id] != nil }
  }

  func uncheckedPlaces(limit: Int) -> [Place] {
    self.remainingPlaces.prefix(limit).filter { self.images[$0.id] == nil }
  }

  /// 새 페이지를 받거나 시간대가 바뀔 때만 남은 카드의 순서를 갱신한다.
  mutating func prioritizeRemaining(hoursByID: [String: String], at date: Date) {
    guard let category = self.category, !self.remainingPlaces.isEmpty else { return }
    let slot = RecommendationTimeSlot(at: date)
    guard self.timeSlots[category] != slot else { return }
    self.timeSlots[category] = slot
    let shuffled = self.remainingPlaces.shuffled()
    self.queues[category] = slot.prioritized(shuffled[...], hoursByID: hoursByID, at: date)[...]
  }

  mutating func markChecked(
    _ places: [Place],
    images: [String: UIImage],
    hoursByID: [String: String] = [:],
    at date: Date = Date()
  ) {
    let hadVisibleCard = !self.readyPlaces.isEmpty
    let failed = Set(places.map(\.id)).subtracting(images.keys)
    if let category = self.category, !failed.isEmpty {
      self.queues[category]?.removeAll { failed.contains($0.id) }
    }
    self.images.merge(images) { _, new in new }

    // 심야에는 첫 묶음의 상세 조회 결과를 반영하되 이미 보고 있는 카드는 바꾸지 않는다.
    guard !hadVisibleCard, let category = self.category,
          RecommendationTimeSlot(at: date) == .night
    else {
      return
    }
    let ready = self.readyPlaces
    let ordered = RecommendationTimeSlot.night.prioritized(ready, hoursByID: hoursByID, at: date)
    self.queues[category]?.replaceSubrange(ready.indices, with: ordered)
  }

  mutating func removeClosedPlaces(hoursByID: [String: String], at date: Date = Date()) {
    guard let category = self.category else { return }
    let closed = self.readyPlaces.filter { place in
      RecommendationHours.isClosed(place.openingHours ?? hoursByID[place.id], at: date)
    }
    guard !closed.isEmpty else { return }
    self.deferredPlaces[category, default: []].append(contentsOf: closed)
    let ids = Set(closed.map(\.id))
    for id in ids { self.images[id] = nil }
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

  /// 마지막 카드에 좋아요를 누른 경우에도 소진보다 선택 완료가 우선이다.
  func emptyState(draft: PlanningDraft) -> EmptyState? {
    guard let category = self.category else { return nil }
    if draft.likedPlacesByCategory[category]?.count == PlanningDraft.maximumLikesPerCategory {
      return .completed
    }
    guard self.nextPage == nil, self.remainingPlaces.isEmpty else {
      return nil
    }
    if self.deferredPlaces[category]?.isEmpty == false,
       !self.swipedCategories.contains(category) {
      return .outsideHours
    }
    if self.swipedCategories.contains(category) { return .exhausted }
    return self.isMaximumRadius ? .maximumRadius : .noPlaces
  }

  mutating func restartCurrentCategory() {
    guard let category = self.category else { return }
    if let seen = self.seenIDs.removeValue(forKey: category) {
      for id in seen { self.images[id] = nil }
    }
    self.swipedCategories.remove(category)
    self.deferredPlaces[category] = nil
    self.timeSlots[category] = nil
    self.queues[category] = []
    self.pages[category] = 1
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
    self.timeSlots[category] = nil
    self.queues[category] = candidates[...]
  }

  mutating func select(_ category: PlaceCategory) {
    guard self.queues[category] != nil else { return }
    self.category = category
  }

  mutating func advance(afterLike: Bool, draft: PlanningDraft) {
    guard let category = self.category, !self.remainingPlaces.isEmpty else { return }
    self.swipedCategories.insert(category)
    if let place = self.queues[category]?.removeFirst() { self.images[place.id] = nil }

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
