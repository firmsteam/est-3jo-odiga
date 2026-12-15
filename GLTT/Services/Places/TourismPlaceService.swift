import Foundation

nonisolated enum TourismPlaceServiceError: Error, Equatable {
  case missingServiceKey
  case invalidCoordinate
  case invalidRadius
  case invalidPagination
  case invalidRequestURL
  case apiError(code: String, message: String)
}

/// 한국관광공사 국문 관광정보 서비스에서 위치 기반 장소를 조회한다.
nonisolated struct TourismPlaceService: Sendable {
  private let serviceKey: String
  private let baseURL: String
  private let httpClient: HTTPClient

  /// 앱 설정에서 일반 인증키(Decoding)와 기본 주소를 읽는다.
  @MainActor
  init(httpClient: HTTPClient = HTTPClient()) {
    self.init(serviceKey: API_KEY_TOURISM, httpClient: httpClient)
  }

  /// 기본 주소는 스킴을 뺀 호스트와 공통 경로로 지정한다.
  init(
    serviceKey: String,
    baseURL: String = BASE_URL_TOURISM,
    httpClient: HTTPClient = HTTPClient()
  ) {
    self.serviceKey = serviceKey
    self.baseURL = baseURL
    self.httpClient = httpClient
  }

  /// 중심 좌표에서 가까운 순으로 조회한다. 반경은 미터, 페이지는 1부터 시작한다.
  /// `regionCode`는 법정동 시도 코드이고 `contentTypeID`는 관광 타입 ID다.
  func fetchNearbyPlaces(
    at coordinate: Coordinate,
    radiusMeters: Int,
    page: Int = 1,
    pageSize: Int = 100,
    regionCode: String? = nil,
    contentTypeID: String? = nil
  ) async throws -> TourismPlacePage {
    guard !self.serviceKey.isEmpty, self.serviceKey != "$(API_KEY_TOURISM)" else {
      throw TourismPlaceServiceError.missingServiceKey
    }
    guard coordinate.isValid else { throw TourismPlaceServiceError.invalidCoordinate }
    guard (1...20_000).contains(radiusMeters) else { throw TourismPlaceServiceError.invalidRadius }
    guard page > 0, pageSize > 0 else { throw TourismPlaceServiceError.invalidPagination }

    let baseURL = self.baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !baseURL.isEmpty,
          baseURL != "$(BASE_URL_TOURISM)",
          !baseURL.contains("://"),
          var components = URLComponents(string: "https://\(baseURL)"),
          let host = components.host, !host.isEmpty,
          components.user == nil,
          components.query == nil,
          components.fragment == nil
    else {
      throw TourismPlaceServiceError.invalidRequestURL
    }
    let basePath = components.percentEncodedPath
    let separator = basePath.hasSuffix("/") ? "" : "/"
    components.percentEncodedPath = "\(basePath)\(separator)locationBasedList2"
    var queryItems = [
      URLQueryItem(name: "serviceKey", value: self.serviceKey),
      URLQueryItem(name: "MobileOS", value: "IOS"),
      URLQueryItem(name: "MobileApp", value: "GLTT"),
      URLQueryItem(name: "_type", value: "json"),
      URLQueryItem(name: "mapX", value: String(coordinate.longitude)),
      URLQueryItem(name: "mapY", value: String(coordinate.latitude)),
      URLQueryItem(name: "radius", value: String(radiusMeters)),
      URLQueryItem(name: "arrange", value: "S"),
      URLQueryItem(name: "pageNo", value: String(page)),
      URLQueryItem(name: "numOfRows", value: String(pageSize))
    ]
    if let regionCode {
      queryItems.append(URLQueryItem(name: "lDongRegnCd", value: regionCode))
    }
    if let contentTypeID {
      queryItems.append(URLQueryItem(name: "contentTypeId", value: contentTypeID))
    }
    components.queryItems = queryItems
    // 서버가 인증키의 '+'를 공백으로 해석하지 않도록 인코딩한다.
    components.percentEncodedQuery = components.percentEncodedQuery?
      .replacingOccurrences(of: "+", with: "%2B")
    guard let url = components.url else { throw TourismPlaceServiceError.invalidRequestURL }

    let result = try await self.httpClient.send(URLRequest(url: url), as: Response.self)
    return result.response.page
  }
}

/// 조회한 장소 한 페이지와 전체 검색 결과 수다.
nonisolated struct TourismPlacePage: Decodable, Sendable {
  let places: [TourismPlace]
  let page: Int
  let pageSize: Int
  let totalCount: Int

  private enum CodingKeys: String, CodingKey {
    case items
    case page = "pageNo"
    case pageSize = "numOfRows"
    case totalCount
  }

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    self.page = try values.decode(Int.self, forKey: .page)
    self.pageSize = try values.decode(Int.self, forKey: .pageSize)
    self.totalCount = try values.decode(Int.self, forKey: .totalCount)
    self.places = try values.decodeIfPresent(Items.self, forKey: .items)?.places ?? []
  }

  private struct Items: Decodable {
    let places: [TourismPlace]

    private enum CodingKeys: String, CodingKey {
      case item
    }

    init(from decoder: Decoder) throws {
      // 조회 결과가 없으면 items가 비어 있는 문자열로 돌아올 수 있다.
      let value = try decoder.singleValueContainer()
      if (try? value.decode(String.self)) == "" {
        self.places = []
      } else {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.places = try values.decodeIfPresent([TourismPlace].self, forKey: .item) ?? []
      }
    }
  }
}

/// 관광 타입과 분류 코드를 보존해 추천 화면에서 앱 카테고리로 변환할 수 있게 한다.
nonisolated struct TourismPlace: Decodable, Sendable {
  let id: String
  let name: String
  let contentTypeID: String
  let classificationCode: String?
  let coordinate: Coordinate
  let thumbnailURL: URL?

  private enum CodingKeys: String, CodingKey {
    case id = "contentid"
    case name = "title"
    case contentTypeID = "contenttypeid"
    case classificationCode = "lclsSystm3"
    case longitude = "mapx"
    case latitude = "mapy"
    case thumbnail = "firstimage2"
    case image = "firstimage"
  }

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    self.id = try values.decode(String.self, forKey: .id)
    self.name = try values.decode(String.self, forKey: .name)
    self.contentTypeID = try values.decode(String.self, forKey: .contentTypeID)
    self.classificationCode = try values.decodeIfPresent(String.self, forKey: .classificationCode)
    self.coordinate = try Coordinate(
      latitude: Self.decodeCoordinate(.latitude, from: values),
      longitude: Self.decodeCoordinate(.longitude, from: values)
    )
    let thumbnail = try values.decodeIfPresent(String.self, forKey: .thumbnail)
    let image = try values.decodeIfPresent(String.self, forKey: .image)
    self.thumbnailURL = [thumbnail, image].compactMap { $0.flatMap(URL.init(string:)) }
      .first { $0.host != nil && ($0.scheme == "https" || $0.scheme == "http") }
  }

  private static func decodeCoordinate(
    _ key: CodingKeys,
    from values: KeyedDecodingContainer<CodingKeys>
  ) throws -> Double {
    if let number = try? values.decode(Double.self, forKey: key) {
      return number
    }
    let text = try values.decode(String.self, forKey: key)
    guard let number = Double(text), number.isFinite else {
      throw DecodingError.dataCorruptedError(
        forKey: key,
        in: values,
        debugDescription: "관광지 좌표를 숫자로 변환할 수 없습니다."
      )
    }
    return number
  }
}

extension TourismPlaceService {
  private struct Response: Decodable {
    let response: Payload

    struct Payload: Decodable {
      let page: TourismPlacePage

      private struct Header: Decodable {
        let resultCode: String
        let resultMsg: String
      }

      private enum CodingKeys: String, CodingKey {
        case header
        case body
      }

      init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let header = try values.decode(Header.self, forKey: .header)
        // HTTP 200이어도 관광공사 결과 코드에 오류가 있으면 호출자에게 알린다.
        guard header.resultCode == "0000" else {
          throw TourismPlaceServiceError.apiError(
            code: header.resultCode,
            message: header.resultMsg
          )
        }
        self.page = try values.decode(TourismPlacePage.self, forKey: .body)
      }
    }
  }
}

