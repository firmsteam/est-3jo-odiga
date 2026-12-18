import Foundation

nonisolated struct RouteGuidanceRequest: Sendable {
  let transportMode: TransportMode
  let stops: [Place]
  let origin: Coordinate?
}

struct RouteGuidanceContent {
  struct Leg {
    let destination: Place
    let segment: RouteSegment?
    var showsPlaceDetails = true
  }

  enum Row {
    case origin(String)
    case step(RouteStep)
    case transfer(String?)
    case destination(Leg, index: Int)
  }

  let transportMode: TransportMode
  let arrivalDate: Date?
  let legs: [Leg]
  var originName = "현재 위치"

  var totalTravelTime: TimeInterval? {
    let times = self.legs.compactMap { $0.segment?.expectedTravelTime }
    guard !times.isEmpty, times.count == self.legs.count else { return nil }
    return times.reduce(0, +)
  }

  var rows: [Row] {
    guard !self.legs.isEmpty else { return [] }

    var rows: [Row] = [.origin(self.originName)]
    for (index, leg) in self.legs.enumerated() {
      var hasTakenBus = false
      for step in leg.segment?.steps ?? [] {
        if step.transportMode == .bus {
          if hasTakenBus {
            rows.append(.transfer(step.busRide?.stops.first))
          }
          hasTakenBus = true
        }
        rows.append(.step(step))
      }
      rows.append(.destination(leg, index: index))
    }
    return rows
  }

  nonisolated static func durationText(_ seconds: TimeInterval) -> String {
    let minutes = Int((seconds / 60).rounded(.up))
    if minutes >= 60 {
      return "\(minutes / 60)시간 \(minutes % 60)분"
    }
    return "\(minutes)분"
  }

  static func distanceText(_ meters: Double) -> String {
    if meters >= 1_000 {
      let kilometers = (meters / 1_000).formatted(.number.precision(.fractionLength(0...1)))
      return "\(kilometers)km"
    }
    return "\(meters.formatted(.number.precision(.fractionLength(0))))m"
  }
}

#if DEBUG
extension RouteGuidanceContent {
  static func preview(for mode: TransportMode) -> Self {
    let destinations = [
      Place(
        id: "preview-cafe",
        name: "카페 하라케케",
        category: .cafe,
        coordinate: Coordinate(latitude: 33.48, longitude: 126.36),
        openingHours: "10:00–22:00"
      ),
      Place(
        id: "preview-restaurant",
        name: "제주 흑돼지 식당",
        category: .restaurant,
        coordinate: Coordinate(latitude: 33.47, longitude: 126.35)
      ),
      Place(
        id: "preview-beach",
        name: "곽지해수욕장",
        category: .nature,
        coordinate: Coordinate(latitude: 33.45, longitude: 126.31)
      )
    ]
    let legs = destinations.enumerated().map { index, destination in
      let steps = Self.previewSteps(for: mode, index: index)
      let segment = RouteSegment(
        distanceMeters: steps.reduce(0) { $0 + $1.distanceMeters },
        expectedTravelTime: steps.compactMap(\.expectedTravelTime).reduce(0, +),
        polyline: [],
        steps: steps
      )
      return Leg(destination: destination, segment: segment)
    }
    let arrivalDate = legs.first?.segment.map { Date().addingTimeInterval($0.expectedTravelTime) }
    return Self(transportMode: mode, arrivalDate: arrivalDate, legs: legs)
  }

  private static func previewSteps(for mode: TransportMode, index: Int) -> [RouteStep] {
    switch mode {
    case .walking:
      let step = Self.previewStep(.walking, meters: 550, minutes: 8, "해안 산책로 이동")
      return [step]
    case .bus:
      let stops = [
        ["애월환승정류장", "애월리", "고내리"],
        ["고내리", "애월고등학교", "애월환승정류장"],
        ["애월환승정류장", "곽지리", "곽지해수욕장"]
      ][index]
      let ride = RouteStep.BusRide(lineNumber: "202", lineType: "간선", stops: stops)
      var steps = [
        Self.previewStep(.walking, meters: 180, minutes: 3, "승차 정류장까지 이동"),
        Self.previewStep(.bus, meters: 2_800, minutes: 14, nil, busRide: ride)
      ]
      if index == 1 {
        let transfer = RouteStep.BusRide(
          lineNumber: "102",
          lineType: "급행",
          stops: ["애월환승정류장", "애월리 입구"]
        )
        steps.append(Self.previewStep(.bus, meters: 1_200, minutes: 6, nil, busRide: transfer))
      }
      steps.append(Self.previewStep(.walking, meters: 120, minutes: 2, "하차 후 도보 이동"))
      return steps
    case .automobile:
      return [Self.previewStep(.automobile, meters: 7_400, minutes: 12, "일주서로 경유")]
    }
  }

  private static func previewStep(
    _ mode: TransportMode,
    meters: Double,
    minutes: Double,
    _ instruction: String?,
    busRide: RouteStep.BusRide? = nil
  ) -> RouteStep {
    RouteStep(
      transportMode: mode,
      distanceMeters: meters,
      expectedTravelTime: minutes * 60,
      instruction: instruction,
      busRide: busRide
    )
  }
}
#endif

