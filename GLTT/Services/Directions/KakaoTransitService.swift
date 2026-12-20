import Foundation

nonisolated enum KakaoTransitServiceError: Error, Equatable {
  case missingRESTAPIKey
  case invalidCoordinate
  case invalidRequestURL
  case invalidResponse
  case apiError(status: String)
}

/// 카카오맵 경로를 앱의 버스 경로로 변환한다.
nonisolated struct KakaoTransitService: Sendable {
  private let restAPIKey: String
  private let httpClient: HTTPClient

  @MainActor
  init(httpClient: HTTPClient = HTTPClient()) {
    self.init(restAPIKey: API_KEY_KAKAO, httpClient: httpClient)
  }

  init(restAPIKey: String, httpClient: HTTPClient = HTTPClient()) {
    self.restAPIKey = restAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
    self.httpClient = httpClient
  }

  /// 응답 순서대로 반환하며, 경로가 없으면 빈 배열을 돌려준다.
  func fetchBusRoutes(
    from origin: Coordinate,
    to destination: Coordinate,
    onResponse: (@Sendable (Data) -> Void)? = nil
  ) async throws -> [RouteSegment] {
    guard !self.restAPIKey.isEmpty, self.restAPIKey != "$(API_KEY_KAKAO)" else {
      throw KakaoTransitServiceError.missingRESTAPIKey
    }
    guard origin.isValid, destination.isValid else {
      throw KakaoTransitServiceError.invalidCoordinate
    }

    var components = URLComponents()
    components.scheme = "https"
    components.host = "dapi.kakao.com"
    components.path = "/v2/routing/publictraffic"
    components.queryItems = [
      URLQueryItem(name: "start_x", value: String(origin.longitude)),
      URLQueryItem(name: "start_y", value: String(origin.latitude)),
      URLQueryItem(name: "end_x", value: String(destination.longitude)),
      URLQueryItem(name: "end_y", value: String(destination.latitude))
    ]
    guard let url = components.url else { throw KakaoTransitServiceError.invalidRequestURL }

    var request = URLRequest(url: url)
    request.httpMethod = "GET"
    request.setValue("KakaoAK \(self.restAPIKey)", forHTTPHeaderField: "Authorization")

    let data = try await self.httpClient.data(for: request) { data in
      guard let onResponse else { return }
      // 카카오는 오류 본문의 메시지에 요청 키를 포함할 수 있다.
      let body = String(decoding: data, as: UTF8.self)
      let redactedBody = body.replacingOccurrences(of: self.restAPIKey, with: "[REDACTED]")
      onResponse(Data(redactedBody.utf8))
    }
    let response = try JSONDecoder().decode(Response.self, from: data)
    switch response.status {
    case "OK":
      guard let routes = response.routes else { throw KakaoTransitServiceError.invalidResponse }
      return routes.filter { $0.properties.type == "BUS" }.map(\.segment)
    case "NO_RESULTS", "STARTNODES_NULL", "ENDNODES_NULL", "EQUAL_POINTS":
      return []
    default:
      throw KakaoTransitServiceError.apiError(status: response.status)
    }
  }
}

extension KakaoTransitService {
  private nonisolated struct Response: Decodable {
    let status: String
    let routes: [Route]?
  }

  private nonisolated struct Route: Decodable {
    struct Properties: Decodable {
      let type: String
      let totalDistance: Int
      let totalTime: Int
    }

    let properties: Properties
    let steps: [Step]

    var segment: RouteSegment {
      RouteSegment(
        distanceMeters: Double(self.properties.totalDistance),
        expectedTravelTime: TimeInterval(self.properties.totalTime),
        polyline: self.steps.flatMap(\.coordinates),
        steps: self.steps.compactMap(\.routeStep)
      )
    }
  }

  private nonisolated struct Step: Decodable {
    struct Properties: Decodable {
      struct Stop: Decodable {
        let name: String
      }

      struct Vehicle: Decodable {
        let type: String?
        let name: String
      }

      let type: String
      let guidance: String?
      let distance: Int
      let time: Int
      let stops: [Stop]?
      let vehicles: [Vehicle]?
    }

    struct Path: Decodable {
      let points: [[Double]]
    }

    let properties: Properties
    let path: Path?

    var coordinates: [Coordinate] {
      (self.path?.points ?? []).compactMap { point in
        guard point.count == 2 else { return nil }
        let coordinate = Coordinate(latitude: point[1], longitude: point[0])
        return coordinate.isValid ? coordinate : nil
      }
    }

    var routeStep: RouteStep? {
      let mode: TransportMode
      var busRide: RouteStep.BusRide?
      switch self.properties.type {
      case "BUS":
        mode = .bus
        if let vehicle = self.properties.vehicles?.first {
          busRide = RouteStep.BusRide(
            lineNumber: vehicle.name,
            lineType: vehicle.type,
            stops: self.properties.stops?.map(\.name) ?? []
          )
        }
      case "WALKING":
        mode = .walking
      default:
        return nil
      }

      return RouteStep(
        transportMode: mode,
        distanceMeters: Double(self.properties.distance),
        expectedTravelTime: TimeInterval(self.properties.time),
        instruction: self.properties.guidance,
        busRide: busRide,
        polyline: self.coordinates,
        walkingStops: mode == .walking ? self.properties.stops?.map(\.name) ?? [] : []
      )
    }
  }
}

