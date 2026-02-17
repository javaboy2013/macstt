import Foundation
import Testing
@testable import MacSTTCore

@MainActor
struct WhisperClientTests {
    @Test
    func sendsJSONPayloadToResponsesEndpoint() async throws {
        let transport = SpyHTTPTransport(statusCode: 200, body: Data("{\"output_text\":\"ok\"}".utf8))
        let client = WhisperClient(apiKey: "k", transport: transport)

        _ = try await client.enhance("hello")

        #expect(transport.lastURL?.absoluteString == "https://api.openai.com/v1/responses")
        #expect(transport.lastHeaders["Authorization"] == "Bearer k")
        #expect(transport.lastHeaders["Content-Type"] == "application/json")

        let payload = try JSONSerialization.jsonObject(with: transport.lastBody ?? Data()) as? [String: Any]
        #expect(payload?["model"] as? String == "gpt-4o-mini")
        #expect(payload?["input"] as? String == "hello")
    }

    @Test
    func sendsMultipartPayloadToTranscriptionsEndpoint_whenAudioFileProvided() async throws {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("macstt-audio-\(UUID().uuidString)")
            .appendingPathExtension("caf")
        try Data("audio-bytes".utf8).write(to: tempURL)
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let transport = SpyHTTPTransport(statusCode: 200, body: Data("{\"text\":\"ok\"}".utf8))
        let client = WhisperClient(apiKey: "k", transport: transport)

        _ = try await client.enhance("hello", audioFileURL: tempURL)

        #expect(transport.lastURL?.absoluteString == "https://api.openai.com/v1/audio/transcriptions")
        #expect(transport.lastHeaders["Authorization"] == "Bearer k")
        #expect(transport.lastHeaders["Content-Type"]?.contains("multipart/form-data; boundary=") == true)
        let bodyString = String(data: transport.lastBody ?? Data(), encoding: .utf8)
        #expect(bodyString?.contains("name=\"model\"") == true)
        #expect(bodyString?.contains("gpt-4o-transcribe") == true)
        #expect(bodyString?.contains("name=\"file\"; filename=\"\(tempURL.lastPathComponent)\"") == true)
    }

    @Test
    func parseOutputTextFromJSONBody() async throws {
        let body = Data("{\"output_text\":\"增强文本\"}".utf8)
        let transport = StubHTTPTransport(statusCode: 200, body: body)
        let client = WhisperClient(apiKey: "k", transport: transport)

        let result = try await client.enhance("hello")

        #expect(result == "增强文本")
    }

    @Test
    func map401_toUnauthorized() async {
        let transport = StubHTTPTransport(statusCode: 401, body: Data())
        let client = WhisperClient(apiKey: "k", transport: transport)

        do {
            _ = try await client.enhance("hello")
            Issue.record("Expected unauthorized error")
        } catch let error as CloudEnhanceError {
            #expect(error == .unauthorized)
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test
    func missingAudioFile_mapsToError() async {
        let transport = StubHTTPTransport(statusCode: 200, body: Data("{\"text\":\"ok\"}".utf8))
        let client = WhisperClient(apiKey: "k", transport: transport)
        let missingURL = URL(fileURLWithPath: "/tmp/macstt-not-exists-\(UUID().uuidString).caf")

        do {
            _ = try await client.enhance("hello", audioFileURL: missingURL)
            Issue.record("Expected missing audio file error")
        } catch let error as CloudEnhanceError {
            #expect(error == .missingAudioFile)
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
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
