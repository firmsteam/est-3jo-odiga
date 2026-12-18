import ImageIO
import UIKit

/// 추천 카드에 필요한 분류표와 장소별 소개 정보를 조회한다.
@MainActor
final class RecommendationDetails {
  private let client: HTTPClient
  private let baseURL: String
  private let serviceKey: String
  private var classifications: [String: String]?
  private(set) var hoursByID: [String: String] = [:]

  convenience init() {
    self.init(client: HTTPClient(), baseURL: BASE_URL_TOURISM, serviceKey: API_KEY_TOURISM)
  }

  init(client: HTTPClient, baseURL: String, serviceKey: String) {
    self.client = client
    self.baseURL = baseURL
    self.serviceKey = serviceKey
  }

  func foodClassifications() async throws -> [String: String] {
    if let classifications = self.classifications { return classifications }
    let items = try await self.items(
      path: "lclsSystmCode2",
      parameters: [
        URLQueryItem(name: "lclsSystmListYn", value: "Y"),
        URLQueryItem(name: "numOfRows", value: "1000")
      ]
    )
    var names: [String: String] = [:]
    for item in items {
      guard let code = item.lclsSystm3, code.hasPrefix("FD") else { continue }
      let labels = [item.lclsSystm2Nm, item.lclsSystm3Nm].compactMap { $0 }
      let name = labels.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
      if !name.isEmpty { names[code] = name }
    }
    self.classifications = names
    return names
  }

  nonisolated func thumbnail(for place: Place) async -> UIImage? {
    guard let url = place.thumbnailURL,
          var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
    else {
      return nil
    }
    components.scheme = "https"
    guard let secureURL = components.url else { return nil }
    let request = URLRequest(url: secureURL, timeoutInterval: 8)
    guard let data = try? await self.client.data(for: request), !Task.isCancelled,
          let source = CGImageSourceCreateWithData(data as CFData, nil),
          CGImageSourceGetStatus(source) == .statusComplete
    else {
      return nil
    }
    // 원본 사진이 큰 경우에도 카드에 필요한 크기까지만 디코딩한다.
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceShouldCacheImmediately: true,
      kCGImageSourceThumbnailMaxPixelSize: 1024
    ]
    guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
          CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete
    else {
      return nil
    }
    return UIImage(cgImage: image)
  }

  func openingHours(for place: Place) async throws -> String? {
    if let hours = self.hoursByID[place.id] { return hours }
    let items = try await self.items(
      path: "detailIntro2",
      parameters: [
        URLQueryItem(name: "contentId", value: place.id),
        URLQueryItem(name: "contentTypeId", value: place.category.tourismTypeID)
      ]
    )
    guard let item = items.first(where: { $0.contentid == nil || $0.contentid == place.id })
    else {
      return nil
    }
    let raw: String?
    switch place.category {
    case .restaurant, .cafe: raw = item.opentimefood
    case .nature: raw = item.usetime
    case .activity: raw = item.usetimeleports
    case .culture: raw = item.usetimeculture
    }
    let hours = raw?.replacingOccurrences(
      of: "(?i)<br\\s*/?>",
      with: "\n",
      options: .regularExpression
    ).trimmingCharacters(in: .whitespacesAndNewlines)
    guard let hours, !hours.isEmpty else { return nil }
    self.hoursByID[place.id] = hours
    return hours
  }

  private func items(path: String, parameters: [URLQueryItem]) async throws -> [Item] {
    guard !self.serviceKey.isEmpty, self.serviceKey != "$(API_KEY_TOURISM)" else {
      throw TourismPlaceServiceError.missingServiceKey
    }
    let base = self.baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !base.contains("://"),
          var url = URLComponents(string: "https://\(base)"),
          url.host == "apis.data.go.kr", url.user == nil,
          url.query == nil, url.fragment == nil
    else {
      throw TourismPlaceServiceError.invalidRequestURL
    }
    url.path += (url.path.hasSuffix("/") ? "" : "/") + path
    url.queryItems = [
      URLQueryItem(name: "serviceKey", value: self.serviceKey),
      URLQueryItem(name: "MobileOS", value: "IOS"),
      URLQueryItem(name: "MobileApp", value: "GLTT"),
      URLQueryItem(name: "_type", value: "json")
    ] + parameters
    url.percentEncodedQuery = url.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
    guard let endpoint = url.url else { throw TourismPlaceServiceError.invalidRequestURL }
    var request = URLRequest(url: endpoint)
    request.timeoutInterval = 8
    let result = try await self.client.send(request, as: Response.self)
    try Task.checkCancellation()
    let header = result.response.header
    guard header.resultCode == "0000" else {
      throw TourismPlaceServiceError.apiError(code: header.resultCode, message: header.resultMsg)
    }
    return result.response.body?.items?.item ?? []
  }

  // MARK: - Response

  private nonisolated struct Response: Decodable {
    let response: Payload

    struct Payload: Decodable {
      let header: Header
      let body: Body?
    }

    struct Header: Decodable {
      let resultCode: String
      let resultMsg: String
    }

    struct Body: Decodable {
      let items: Items?
    }

    struct Items: Decodable {
      let item: [Item]

      init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer()
        if (try? value.decode(String.self)) == "" {
          self.item = []
        } else {
          self.item = try value.decode([String: [Item]].self)["item"] ?? []
        }
      }
    }
  }

  private nonisolated struct Item: Decodable {
    let contentid: String?
    let lclsSystm3: String?
    let lclsSystm2Nm: String?
    let lclsSystm3Nm: String?
    let opentimefood: String?
    let usetime: String?
    let usetimeleports: String?
    let usetimeculture: String?
  }
}
