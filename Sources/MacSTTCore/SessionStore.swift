import Foundation

public final class SessionStore {
    public enum State: Equatable {
        case idle
        case recording
        case readyLocal(String)
        case enhancing
        case readyEnhanced(String)
        case error(String)
    }

    public private(set) var state: State
    public private(set) var lastEnhanceError: CloudEnhanceError?

    private let permissionService: PermissionService
    private let clipboardService: ClipboardService
    private let cloudService: CloudEnhanceService
    private var buffer: String
    private var latestRecordingFileURL: URL?

    public init(
        permissionService: PermissionService = AllowAllPermissionService(),
        clipboardService: ClipboardService = NullClipboardService(),
        cloudService: CloudEnhanceService = NoopCloudEnhanceService()
    ) {
        self.permissionService = permissionService
        self.clipboardService = clipboardService
        self.cloudService = cloudService
        buffer = ""
        latestRecordingFileURL = nil
        state = .idle
        lastEnhanceError = nil
    }

    public func startLocal() {
        state = .recording
    }

    public func startRequested() {
        guard permissionService.microphoneGranted() else {
            state = .error("Microphone permission denied")
            return
        }

        guard permissionService.speechGranted() else {
            state = .error("Speech recognition permission denied")
            return
        }

        buffer = ""
        state = .recording
        lastEnhanceError = nil
        latestRecordingFileURL = nil
    }

    public func appendPartial(_ text: String) {
        guard state == .recording else { return }
        buffer += text
    }

    public func stopLocal() {
        guard state == .recording else { return }
        let finalText = buffer
        clipboardService.write(finalText)
        state = .readyLocal(finalText)
        buffer = ""
    }

    public func fail(_ message: String) {
        state = .error(message)
        buffer = ""
        lastEnhanceError = nil
    }

    public func updateLatestRecordingFileURL(_ url: URL?) {
        latestRecordingFileURL = url
    }

    @MainActor
    public func enhanceCurrentTranscript() async {
        guard case .readyLocal(let localText) = state else { return }
        state = .enhancing
        lastEnhanceError = nil

        do {
            let enhanced = try await cloudService.enhance(
                localText,
                audioFileURL: latestRecordingFileURL
            )
            clipboardService.write(enhanced)
            state = .readyEnhanced(enhanced)
            lastEnhanceError = nil
        } catch let error as CloudEnhanceError {
            lastEnhanceError = error
            state = .readyLocal(localText)
        } catch {
            lastEnhanceError = .unknown
            state = .readyLocal(localText)
        }
    }
}
