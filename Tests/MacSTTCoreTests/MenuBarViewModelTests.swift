import Foundation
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

    @Test
    func hotkeyToggle_startsAndStopsLiveService() {
        let store = SessionStore(permissionService: StubPermissionService(micGranted: true, speechGranted: true))
        let liveService = SpyLiveTranscriptionService()
        let viewModel = MenuBarViewModel(store: store, liveService: liveService)

        viewModel.onHotkeyPressed()
        #expect(liveService.startCallCount == 1)

        liveService.lastSegmentHandler?("你好")
        viewModel.onHotkeyPressed()

        #expect(liveService.stopCallCount == 1)
        #expect(store.state == .readyLocal("你好"))
    }

    @Test
    func startWhenLiveServiceFails_setsFailureState() {
        let store = SessionStore(permissionService: StubPermissionService(micGranted: true, speechGranted: true))
        let liveService = SpyLiveTranscriptionService(shouldThrow: true)
        let viewModel = MenuBarViewModel(store: store, liveService: liveService)

        viewModel.onHotkeyPressed()

        #expect(viewModel.displayState == "Live transcription failed")
        #expect(store.state == .error("Live transcription failed"))
    }

    @Test
    func enhanceWhenMissingAPIKey_updatesDisplayState() async {
        let store = SessionStore(
            permissionService: StubPermissionService(micGranted: true, speechGranted: true),
            clipboardService: SpyClipboardService(),
            cloudService: StubCloudEnhanceService(result: .failure(.missingAPIKey))
        )
        let viewModel = MenuBarViewModel(store: store)

        store.startRequested()
        store.appendPartial("测试")
        store.stopLocal()

        await viewModel.enhanceNow()

        #expect(viewModel.displayState == "Set OpenAI API key first")
        #expect(store.state == .readyLocal("测试"))
    }

    @Test
    func enhanceWhenUnauthorized_updatesDisplayState() async {
        let store = SessionStore(
            permissionService: StubPermissionService(micGranted: true, speechGranted: true),
            clipboardService: SpyClipboardService(),
            cloudService: StubCloudEnhanceService(result: .failure(.unauthorized))
        )
        let viewModel = MenuBarViewModel(store: store)

        store.startRequested()
        store.appendPartial("测试")
        store.stopLocal()

        await viewModel.enhanceNow()

        #expect(viewModel.displayState == "OpenAI API key is invalid")
        #expect(store.state == .readyLocal("测试"))
    }
}

private struct TestLiveServiceError: Error {}

private final class SpyLiveTranscriptionService: LiveTranscriptionService {
    var startCallCount = 0
    var stopCallCount = 0
    var lastSegmentHandler: ((String) -> Void)?
    var stopReturnURL: URL?
    private let shouldThrow: Bool

    init(shouldThrow: Bool = false) {
        self.shouldThrow = shouldThrow
    }

    func start(onSegment: @escaping (String) -> Void) throws {
        startCallCount += 1
        lastSegmentHandler = onSegment
        if shouldThrow {
            throw TestLiveServiceError()
        }
    }

    func stop() -> URL? {
        stopCallCount += 1
        return stopReturnURL
    }
}
