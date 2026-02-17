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
            let recordingFileURL = liveService.stop()
            store.updateLatestRecordingFileURL(recordingFileURL)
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
                    _ = liveService.stop()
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
            switch store.lastEnhanceError {
            case .missingAPIKey:
                displayState = "Set OpenAI API key first"
            case .unauthorized:
                displayState = "OpenAI API key is invalid"
            case .timeout:
                displayState = "Cloud request timed out"
            case .network:
                displayState = "Network error while enhancing"
            case .missingAudioFile:
                displayState = "No recording file to enhance"
            case .unknown:
                displayState = "Cloud enhance failed"
            case nil:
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
