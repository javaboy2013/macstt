import Testing
@testable import MacSTTCore

@MainActor
struct LocalFlowIntegrationTests {
    @Test
    func fullLocalFlow_startSpeakStop_entersReadyLocal() {
        let clipboard = SpyClipboardService()
        let store = SessionStore(
            permissionService: StubPermissionService(micGranted: true, speechGranted: true),
            clipboardService: clipboard
        )
        let viewModel = MenuBarViewModel(store: store)

        viewModel.onHotkeyPressed()
        store.appendPartial("测试")
        viewModel.onHotkeyPressed()

        #expect(store.state == .readyLocal("测试"))
        #expect(clipboard.lastValue == "测试")
        #expect(viewModel.displayState == "Ready")
    }
}
