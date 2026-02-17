public protocol PermissionService {
    func microphoneGranted() -> Bool
    func speechGranted() -> Bool
}

public struct AllowAllPermissionService: PermissionService {
    public init() {}

    public func microphoneGranted() -> Bool { true }
    public func speechGranted() -> Bool { true }
}

public struct StubPermissionService: PermissionService {
    public let micGranted: Bool
    public let speechGrantedValue: Bool

    public init(micGranted: Bool, speechGranted: Bool) {
        self.micGranted = micGranted
        self.speechGrantedValue = speechGranted
    }

    public func microphoneGranted() -> Bool { micGranted }
    public func speechGranted() -> Bool { speechGrantedValue }
}
