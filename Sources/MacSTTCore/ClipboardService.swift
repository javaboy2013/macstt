public protocol ClipboardService {
    func write(_ text: String)
}

public struct NullClipboardService: ClipboardService {
    public init() {}
    public func write(_ text: String) {}
}

public final class SpyClipboardService: ClipboardService {
    public private(set) var lastValue: String?

    public init() {}

    public func write(_ text: String) {
        lastValue = text
    }
}
