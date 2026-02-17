import Foundation

public protocol LiveTranscriptionService {
    func start(onSegment: @escaping (String) -> Void) throws
    func stop() -> URL?
}

public struct NoopLiveTranscriptionService: LiveTranscriptionService {
    public init() {}

    public func start(onSegment: @escaping (String) -> Void) throws {}

    public func stop() -> URL? { nil }
}
