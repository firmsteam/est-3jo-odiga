import Foundation

nonisolated enum HTTPClientError: Error, Equatable {
  case invalidResponse
  case unexpectedStatusCode(Int)
}

/// 각 서비스에서 구성한 HTTP 요청을 보내고 응답의 상태 코드를 확인한다.
nonisolated struct HTTPClient: Sendable {
  private let session: URLSession

  /// 화면과 서비스를 실제 API 없이 검증할 때 다른 세션을 주입할 수 있다.
  init(session: URLSession = .shared) {
    self.session = session
  }

  /// 성공한 HTTP 응답의 본문을 반환한다. 콜백은 상태 코드 검사 전에 실행한다.
  func data(
    for request: URLRequest,
    onResponse: (@Sendable (Data) -> Void)? = nil
  ) async throws -> Data {
    let (data, response) = try await self.session.data(for: request)
    guard let response = response as? HTTPURLResponse else {
      throw HTTPClientError.invalidResponse
    }
    onResponse?(data)
    guard (200..<300).contains(response.statusCode) else {
      throw HTTPClientError.unexpectedStatusCode(response.statusCode)
    }
    return data
  }

  /// 성공한 HTTP 응답의 JSON을 지정한 Swift 타입으로 변환한다.
  func send<Response: Decodable>(
    _ request: URLRequest,
    as type: Response.Type,
    decoder: JSONDecoder = JSONDecoder()
  ) async throws -> Response {
    let data = try await self.data(for: request)
    return try decoder.decode(type, from: data)
  }
}

