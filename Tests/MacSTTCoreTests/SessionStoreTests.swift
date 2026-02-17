import Testing
@testable import MacSTTCore

struct SessionStoreTests {
    @Test
    func startFromIdle_entersRecording() {
        let store = SessionStore()
        #expect(store.state == .idle)

        store.startLocal()

        #expect(store.state == .recording)
    }
}
