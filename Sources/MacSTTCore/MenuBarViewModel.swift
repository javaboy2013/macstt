import Foundation

@MainActor
public final class MenuBarViewModel: ObservableObject {
    @Published public private(set) var displayState: String = "Idle"

    private let store: SessionStore

    public init(store: SessionStore) {
        self.store = store
    }

    public func onHotkeyPressed() {
        switch store.state {
        case .recording:
            store.stopLocal()
            displayState = "Ready"
        default:
            store.startRequested()
            switch store.state {
            case .recording:
                displayState = "Recording"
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
            displayState = "Ready"
        case .error(let message):
            displayState = message
        default:
            break
        }
    }
}
