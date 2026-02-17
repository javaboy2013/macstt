import Testing
@testable import MacSTTCore

@MainActor
struct CloudEnhanceTests {
    @Test
    func enhanceFailure_keepsLocalTranscript() async {
        let cloud = StubCloudEnhanceService(result: .failure(.network))
        let store = SessionStore(
            permissionService: StubPermissionService(micGranted: true, speechGranted: true),
            clipboardService: SpyClipboardService(),
            cloudService: cloud
        )

        store.startRequested()
        store.appendPartial("今天天气")
        store.stopLocal()

        await store.enhanceCurrentTranscript()

        #expect(store.state == .readyLocal("今天天气"))
    }

    @Test
    func enhanceFailure_recordsLastEnhanceError() async {
        let cloud = StubCloudEnhanceService(result: .failure(.missingAPIKey))
        let store = SessionStore(
            permissionService: StubPermissionService(micGranted: true, speechGranted: true),
            clipboardService: SpyClipboardService(),
            cloudService: cloud
        )

        store.startRequested()
        store.appendPartial("你好")
        store.stopLocal()

        await store.enhanceCurrentTranscript()

        #expect(store.lastEnhanceError == .missingAPIKey)
        #expect(store.state == .readyLocal("你好"))
    }
}
