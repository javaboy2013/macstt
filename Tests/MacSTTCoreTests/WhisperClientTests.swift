import Foundation
import Testing
@testable import MacSTTCore

@MainActor
struct WhisperClientTests {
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
}
