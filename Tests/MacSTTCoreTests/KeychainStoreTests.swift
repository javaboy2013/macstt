import Testing
@testable import MacSTTCore

struct KeychainStoreTests {
    @Test
    func roundTrip_saveAndRead() throws {
        let store = InMemoryKeychainStore()

        try store.save(apiKey: "abc")

        #expect(try store.readAPIKey() == "abc")
    }
}
