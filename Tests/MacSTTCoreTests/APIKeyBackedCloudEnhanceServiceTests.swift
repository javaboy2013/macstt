import Foundation
import Testing
@testable import MacSTTCore

@MainActor
struct APIKeyBackedCloudEnhanceServiceTests {
    @Test
    func enhanceWithoutAPIKey_throwsMissingKey() async {
        let service = APIKeyBackedCloudEnhanceService(
            keyStore: InMemoryKeychainStore(),
            transport: StubHTTPTransport(statusCode: 200, body: Data("ok".utf8))
        )

        do {
            _ = try await service.enhance("你好")
            Issue.record("Expected missing API key error")
        } catch let error as CloudEnhanceError {
            #expect(error == .missingAPIKey)
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test
    func enhanceWithAPIKey_passesBearerHeaderAndReturnsText() async throws {
        let keyStore = InMemoryKeychainStore()
        try keyStore.save(apiKey: "sk-test")
        let transport = SpyHTTPTransport(statusCode: 200, body: Data("{\"output_text\":\"增强后\"}".utf8))
        let service = APIKeyBackedCloudEnhanceService(
            keyStore: keyStore,
            transport: transport
        )

        let result = try await service.enhance("今天天气")

        #expect(result == "增强后")
        #expect(transport.lastHeaders["Authorization"] == "Bearer sk-test")
        #expect(transport.lastHeaders["Content-Type"] == "application/json")
        let payload = try JSONSerialization.jsonObject(with: transport.lastBody ?? Data()) as? [String: Any]
        #expect(payload?["model"] as? String == "gpt-4o-mini")
        #expect(payload?["input"] as? String == "今天天气")
    }

    @Test
    func enhanceWithAudioFile_usesTranscriptionsEndpoint() async throws {
        let keyStore = InMemoryKeychainStore()
        try keyStore.save(apiKey: "sk-test")

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("macstt-audio-\(UUID().uuidString)")
            .appendingPathExtension("caf")
        try Data("audio-bytes".utf8).write(to: tempURL)
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let transport = SpyHTTPTransport(statusCode: 200, body: Data("{\"text\":\"增强后\"}".utf8))
        let service = APIKeyBackedCloudEnhanceService(
            keyStore: keyStore,
            transport: transport
        )

        let result = try await service.enhance("今天天气", audioFileURL: tempURL)

        #expect(result == "增强后")
        #expect(transport.lastURL?.absoluteString == "https://api.openai.com/v1/audio/transcriptions")
        #expect(transport.lastHeaders["Content-Type"]?.contains("multipart/form-data; boundary=") == true)
    }
}

@MainActor
private final class SpyHTTPTransport: HTTPTransport {
    private(set) var lastURL: URL?
    private(set) var lastHeaders: [String: String] = [:]
    private(set) var lastBody: Data?

    private let statusCode: Int
    private let body: Data

    init(statusCode: Int, body: Data) {
        self.statusCode = statusCode
        self.body = body
    }

    func post(url: URL, headers: [String : String], body: Data) async throws -> (Int, Data) {
        lastURL = url
        lastHeaders = headers
        lastBody = body
        return (statusCode, self.body)
    }
}
