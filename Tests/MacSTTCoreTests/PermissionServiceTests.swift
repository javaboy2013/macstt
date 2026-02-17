import Testing
@testable import MacSTTCore

struct PermissionServiceTests {
    @Test
    func startWhenMicDenied_setsErrorState() {
        let permission = StubPermissionService(micGranted: false, speechGranted: true)
        let store = SessionStore(permissionService: permission)

        store.startRequested()

        #expect(store.state == .error("Microphone permission denied"))
    }
}
