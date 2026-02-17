import Foundation

public protocol HTTPTransport {
    @MainActor
    func post(url: URL, headers: [String: String], body: Data) async throws -> (Int, Data)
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

        let (status, responseBody) = try await transport.post(
            url: endpoint,
            headers: ["Authorization": "Bearer \(apiKey)"],
            body: payload
        )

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
