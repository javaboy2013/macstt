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
    private let model: String

    public init(
        apiKey: String,
        transport: HTTPTransport,
        model: String = "gpt-4o-mini"
    ) {
        self.apiKey = apiKey
        self.transport = transport
        self.model = model
    }

    @MainActor
    public func enhance(_ text: String) async throws -> String {
        let endpoint = URL(string: "https://api.openai.com/v1/responses")!
        let payload: Data

        do {
            payload = try JSONEncoder().encode(
                ResponsesRequest(model: model, input: text)
            )
        } catch {
            throw CloudEnhanceError.unknown
        }

        let responseBody: Data
        let status: Int

        do {
            (status, responseBody) = try await transport.post(
                url: endpoint,
                headers: [
                    "Authorization": "Bearer \(apiKey)",
                    "Content-Type": "application/json"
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

        guard let output = parseOutputText(from: responseBody) else {
            throw CloudEnhanceError.unknown
        }

        return output
    }

    private func parseOutputText(from data: Data) -> String? {
        guard let decoded = try? JSONDecoder().decode(ResponsesResponse.self, from: data) else {
            return nil
        }

        if let outputText = decoded.outputText?.trimmingCharacters(in: .whitespacesAndNewlines),
           !outputText.isEmpty {
            return outputText
        }

        if let plainText = decoded.text?.trimmingCharacters(in: .whitespacesAndNewlines),
           !plainText.isEmpty {
            return plainText
        }

        for item in decoded.output ?? [] {
            for content in item.content ?? [] {
                if let text = content.text?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !text.isEmpty {
                    return text
                }
            }
        }

        return nil
    }
}

private struct ResponsesRequest: Encodable {
    let model: String
    let input: String
}

private struct ResponsesResponse: Decodable {
    let outputText: String?
    let text: String?
    let output: [ResponsesOutput]?

    private enum CodingKeys: String, CodingKey {
        case outputText = "output_text"
        case text
        case output
    }
}

private struct ResponsesOutput: Decodable {
    let content: [ResponsesContent]?
}

private struct ResponsesContent: Decodable {
    let text: String?
}
