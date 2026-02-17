import Testing
@testable import MacSTTCore

@MainActor
struct MenuBarViewModelTests {
    @Test
    func hotkeyToggle_callsStartThenStop() {
        let store = SessionStore(permissionService: StubPermissionService(micGranted: true, speechGranted: true))
        let viewModel = MenuBarViewModel(store: store)

        viewModel.onHotkeyPressed()
        #expect(viewModel.displayState == "Recording")

        viewModel.onHotkeyPressed()
        #expect(viewModel.displayState == "Ready")
    }
}
