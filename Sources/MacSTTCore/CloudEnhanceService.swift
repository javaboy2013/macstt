import Foundation

public enum CloudEnhanceError: Error, Equatable {
    case network
    case unauthorized
    case missingAPIKey
    case missingAudioFile
    case timeout
    case unknown
}

public protocol CloudEnhanceService {
    @MainActor
    func enhance(_ text: String, audioFileURL: URL?) async throws -> String
}

public extension CloudEnhanceService {
    @MainActor
    func enhance(_ text: String) async throws -> String {
        try await enhance(text, audioFileURL: nil)
    }
}

public struct NoopCloudEnhanceService: CloudEnhanceService {
    public init() {}

    @MainActor
    public func enhance(_ text: String, audioFileURL: URL?) async throws -> String {
        text
    }
}

public struct StubCloudEnhanceService: CloudEnhanceService {
    public let result: Result<String, CloudEnhanceError>

    public init(result: Result<String, CloudEnhanceError>) {
        self.result = result
    }

    @MainActor
    public func enhance(_ text: String, audioFileURL: URL?) async throws -> String {
        switch result {
        case .success(let value):
            return value
        case .failure(let error):
            throw error
        }
    }
}

public final class APIKeyBackedCloudEnhanceService: CloudEnhanceService {
    private let keyStore: APIKeyStore
    private let transport: HTTPTransport

    public init(keyStore: APIKeyStore, transport: HTTPTransport) {
        self.keyStore = keyStore
        self.transport = transport
    }

    @MainActor
    public func enhance(_ text: String, audioFileURL: URL?) async throws -> String {
        guard let key = try keyStore.readAPIKey()?
            .trimmingCharacters(in: .whitespacesAndNewlines),
            !key.isEmpty else {
            throw CloudEnhanceError.missingAPIKey
        }

        return try await WhisperClient(apiKey: key, transport: transport).enhance(
            text,
            audioFileURL: audioFileURL
        )
    }
}
