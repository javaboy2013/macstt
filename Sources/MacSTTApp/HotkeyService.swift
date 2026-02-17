import Carbon.HIToolbox

@MainActor
final class HotkeyService {
    enum HotkeyServiceError: Error {
        case installHandlerFailed(OSStatus)
        case registerFailed(OSStatus)
    }

    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private var callbackBox: Unmanaged<HotkeyCallbackBox>?

    func registerDefaultHotkey(handler: @escaping () -> Void) throws {
        try register(keyCode: UInt32(kVK_ANSI_R), modifiers: UInt32(cmdKey | shiftKey), handler: handler)
    }

    func register(keyCode: UInt32, modifiers: UInt32, handler: @escaping () -> Void) throws {
        unregister()

        let box = Unmanaged.passRetained(HotkeyCallbackBox(handler: handler))
        callbackBox = box

        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: OSType(kEventHotKeyPressed)
        )

        let installStatus = InstallEventHandler(
            GetEventDispatcherTarget(),
            { _, eventRef, userData in
                guard let eventRef, let userData else { return noErr }

                var hotKeyID = EventHotKeyID()
                let status = GetEventParameter(
                    eventRef,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )

                if status == noErr {
                    let box = Unmanaged<HotkeyCallbackBox>.fromOpaque(userData).takeUnretainedValue()
                    box.handler()
                }

                return noErr
            },
            1,
            &eventSpec,
            box.toOpaque(),
            &eventHandlerRef
        )

        guard installStatus == noErr else {
            box.release()
            callbackBox = nil
            throw HotkeyServiceError.installHandlerFailed(installStatus)
        }

        let hotKeyID = EventHotKeyID(
            signature: fourCharCode("MSTT"),
            id: 1
        )

        let registerStatus = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetEventDispatcherTarget(),
            0,
            &hotKeyRef
        )

        guard registerStatus == noErr else {
            unregister()
            throw HotkeyServiceError.registerFailed(registerStatus)
        }
    }

    func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }

        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }

        if let callbackBox {
            callbackBox.release()
            self.callbackBox = nil
        }
    }
}

private final class HotkeyCallbackBox {
    let handler: () -> Void

    init(handler: @escaping () -> Void) {
        self.handler = handler
    }
}

private func fourCharCode(_ string: String) -> OSType {
    var result: UInt32 = 0
    for scalar in string.unicodeScalars.prefix(4) {
        result = (result << 8) + scalar.value
    }
    return result
}
