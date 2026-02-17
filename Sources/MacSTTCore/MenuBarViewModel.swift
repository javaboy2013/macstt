import Foundation

@MainActor
public final class MenuBarViewModel: ObservableObject {
    @Published public private(set) var displayState: String = "Idle"

    private let store: SessionStore
    private let liveService: LiveTranscriptionService

    public init(
        store: SessionStore,
        liveService: LiveTranscriptionService = NoopLiveTranscriptionService()
    ) {
        self.store = store
        self.liveService = liveService
    }

    public func onHotkeyPressed() {
        switch store.state {
        case .recording:
            liveService.stop()
            store.stopLocal()
            displayState = "Ready"
        default:
            store.startRequested()
            switch store.state {
            case .recording:
                do {
                    try liveService.start { [weak self] segment in
                        self?.store.appendPartial(segment)
                    }
                    displayState = "Recording"
                } catch {
                    liveService.stop()
                    store.fail("Live transcription failed")
                    displayState = "Live transcription failed"
                }
            case .error(let message):
                displayState = message
            default:
                displayState = "Idle"
            }
        }
    }

    public func enhanceNow() async {
        await store.enhanceCurrentTranscript()
        switch store.state {
        case .readyEnhanced:
            displayState = "Enhanced"
        case .readyLocal:
            if store.lastEnhanceError == .missingAPIKey {
                displayState = "Set OpenAI API key first"
            } else if store.lastEnhanceError != nil {
                displayState = "Cloud enhance failed"
            } else {
                displayState = "Ready"
            }
        case .error(let message):
            displayState = message
        default:
            break
        }
    }

    public var shouldShowPermissionRecovery: Bool {
        displayState.localizedCaseInsensitiveContains("permission denied")
    }
}
