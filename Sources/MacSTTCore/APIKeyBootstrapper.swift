import Foundation

public protocol APIKeySource {
    func readAPIKey() -> String?
}

public struct APIKeyBootstrapper {
    public enum Result: Equatable {
        case alreadyPresent
        case imported
        case unavailable
    }

    private let keyStore: APIKeyStore
    private let sources: [APIKeySource]

    public init(keyStore: APIKeyStore, sources: [APIKeySource]) {
        self.keyStore = keyStore
        self.sources = sources
    }

    public func importIfNeeded() throws -> Result {
        if let existing = try keyStore.readAPIKey()?.trimmingCharacters(in: .whitespacesAndNewlines),
           !existing.isEmpty {
            return .alreadyPresent
        }

        for source in sources {
            guard let candidate = source.readAPIKey()?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !candidate.isEmpty else {
                continue
            }

            try keyStore.save(apiKey: candidate)
            return .imported
        }

        return .unavailable
    }
}
