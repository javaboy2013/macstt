import Testing
@testable import MacSTTCore

struct TranscriptFlowTests {
    @Test
    func stopWritesTranscriptToClipboard() {
        let clipboard = SpyClipboardService()
        let store = SessionStore(
            permissionService: StubPermissionService(micGranted: true, speechGranted: true),
            clipboardService: clipboard
        )

        store.startRequested()
        store.appendPartial("你好")
        store.appendPartial("世界")
        store.stopLocal()

        #expect(clipboard.lastValue == "你好世界")
        #expect(store.state == .readyLocal("你好世界"))
    }
}
