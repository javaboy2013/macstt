import Testing
@testable import MacSTTCore

struct APIKeyBootstrapperTests {
    @Test
    func importIfNeeded_withExistingKey_keepsCurrentValue() throws {
        let store = InMemoryKeychainStore()
        try store.save(apiKey: "existing")
        let bootstrapper = APIKeyBootstrapper(
            keyStore: store,
            sources: [StubAPIKeySource(value: "from-env")]
        )

        let result = try bootstrapper.importIfNeeded()

        #expect(result == .alreadyPresent)
        #expect(try store.readAPIKey() == "existing")
    }

    @Test
    func importIfNeeded_withoutKey_importsFromFirstNonEmptySource() throws {
        let store = InMemoryKeychainStore()
        let bootstrapper = APIKeyBootstrapper(
            keyStore: store,
            sources: [
                StubAPIKeySource(value: "  "),
                StubAPIKeySource(value: "sk-auto"),
                StubAPIKeySource(value: "sk-other")
            ]
        )

        let result = try bootstrapper.importIfNeeded()

        #expect(result == .imported)
        #expect(try store.readAPIKey() == "sk-auto")
    }

    @Test
    func importIfNeeded_withoutAnySource_returnsUnavailable() throws {
        let store = InMemoryKeychainStore()
        let bootstrapper = APIKeyBootstrapper(
            keyStore: store,
            sources: [StubAPIKeySource(value: nil), StubAPIKeySource(value: "")]
        )

        let result = try bootstrapper.importIfNeeded()

        #expect(result == .unavailable)
        #expect(try store.readAPIKey() == nil)
    }
}

private struct StubAPIKeySource: APIKeySource {
    let value: String?

    func readAPIKey() -> String? {
        value
    }
}
