import Foundation

public protocol HTTPTransport {
    @MainActor
    func post(url: URL, headers: [String: String], body: Data) async throws -> (Int, Data)
}

public struct URLSessionHTTPTransport: HTTPTransport {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    @MainActor
    public func post(url: URL, headers: [String : String], body: Data) async throws -> (Int, Data) {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = body
        headers.forEach { request.setValue($0.value, forHTTPHeaderField: $0.key) }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw CloudEnhanceError.unknown
        }

        return (http.statusCode, data)
    }
}

public struct StubHTTPTransport: HTTPTransport {
    public let statusCode: Int
    public let body: Data

    public init(statusCode: Int, body: Data) {
        self.statusCode = statusCode
        self.body = body
    }

    @MainActor
    public func post(url: URL, headers: [String : String], body: Data) async throws -> (Int, Data) {
        (statusCode, self.body)
    }
}

public struct WhisperClient: CloudEnhanceService {
    private let apiKey: String
    private let transport: HTTPTransport

    public init(apiKey: String, transport: HTTPTransport) {
        self.apiKey = apiKey
        self.transport = transport
    }

    @MainActor
    public func enhance(_ text: String) async throws -> String {
        let endpoint = URL(string: "https://api.openai.com/v1/audio/transcriptions")!
        let payload = Data(text.utf8)
        let responseBody: Data
        let status: Int

        do {
            (status, responseBody) = try await transport.post(
                url: endpoint,
                headers: [
                    "Authorization": "Bearer \(apiKey)",
                    "Content-Type": "text/plain; charset=utf-8"
                ],
                body: payload
            )
        } catch let error as URLError {
            if error.code == .timedOut {
                throw CloudEnhanceError.timeout
            }
            throw CloudEnhanceError.network
        } catch {
            throw CloudEnhanceError.unknown
        }

        if status == 401 {
            throw CloudEnhanceError.unauthorized
        }

        if status >= 500 {
            throw CloudEnhanceError.network
        }

        if status >= 400 {
            throw CloudEnhanceError.unknown
        }

        guard let output = String(data: responseBody, encoding: .utf8), !output.isEmpty else {
            throw CloudEnhanceError.unknown
        }

        return output
    }
}
