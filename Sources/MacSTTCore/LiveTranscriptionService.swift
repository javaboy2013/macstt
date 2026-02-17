public protocol LiveTranscriptionService {
    func start(onSegment: @escaping (String) -> Void) throws
    func stop()
}

public struct NoopLiveTranscriptionService: LiveTranscriptionService {
    public init() {}

    public func start(onSegment: @escaping (String) -> Void) throws {}

    public func stop() {}
}
