import Foundation

@MainActor
final class HotkeyService {
    private var handler: (() -> Void)?

    func register(handler: @escaping () -> Void) {
        self.handler = handler
    }

    func triggerForTesting() {
        handler?()
    }
}
