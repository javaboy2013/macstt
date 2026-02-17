import Foundation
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

    @Test
    func enhanceUsesLatestRecordingFileURL_whenAvailable() async throws {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("macstt-test-\(UUID().uuidString)")
            .appendingPathExtension("caf")
        try Data("audio".utf8).write(to: tempURL)
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let cloud = SpyCloudEnhanceService()
        let store = SessionStore(
            permissionService: StubPermissionService(micGranted: true, speechGranted: true),
            clipboardService: SpyClipboardService(),
            cloudService: cloud
        )

        store.startRequested()
        store.appendPartial("你好")
        store.stopLocal()
        store.updateLatestRecordingFileURL(tempURL)

        await store.enhanceCurrentTranscript()

        #expect(cloud.lastAudioFileURL == tempURL)
        #expect(store.state == .readyEnhanced("增强结果"))
    }
}

@MainActor
private final class SpyCloudEnhanceService: CloudEnhanceService {
    private(set) var lastAudioFileURL: URL?

    func enhance(_ text: String, audioFileURL: URL?) async throws -> String {
        lastAudioFileURL = audioFileURL
        return "增强结果"
    }
}
