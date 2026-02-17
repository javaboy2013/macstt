public enum CloudEnhanceError: Error, Equatable {
    case network
    case unauthorized
    case timeout
    case unknown
}

public protocol CloudEnhanceService {
    @MainActor
    func enhance(_ text: String) async throws -> String
}

public struct NoopCloudEnhanceService: CloudEnhanceService {
    public init() {}

    @MainActor
    public func enhance(_ text: String) async throws -> String {
        text
    }
}

public struct StubCloudEnhanceService: CloudEnhanceService {
    public let result: Result<String, CloudEnhanceError>

    public init(result: Result<String, CloudEnhanceError>) {
        self.result = result
    }

    @MainActor
    public func enhance(_ text: String) async throws -> String {
        switch result {
        case .success(let value):
            return value
        case .failure(let error):
            throw error
        }
    }
}
