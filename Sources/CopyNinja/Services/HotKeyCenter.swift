import Carbon.HIToolbox
import Foundation
import Sauce

final class HotKeyCenter {
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    private var keyboardLayoutObserver: NSObjectProtocol?
    private var action: (() -> Void)?

    deinit {
        unregister()
    }

    func register(action: @escaping () -> Void) {
        unregister()
        self.action = action

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData in
                guard let userData else {
                    return noErr
                }

                let center = Unmanaged<HotKeyCenter>.fromOpaque(userData).takeUnretainedValue()
                center.action?()
                return noErr
            },
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandler
        )

        registerHotKeyForCurrentLayout()

        keyboardLayoutObserver = NotificationCenter.default.addObserver(
            forName: .SauceSelectedKeyboardInputSourceChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.registerHotKeyForCurrentLayout()
        }
    }

    func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }

        if let eventHandler {
            RemoveEventHandler(eventHandler)
            self.eventHandler = nil
        }

        if let keyboardLayoutObserver {
            NotificationCenter.default.removeObserver(keyboardLayoutObserver)
            self.keyboardLayoutObserver = nil
        }

        action = nil
    }

    private func registerHotKeyForCurrentLayout() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }

        let hotKeyID = EventHotKeyID(signature: fourCharCode("CPNJ"), id: 1)
        RegisterEventHotKey(
            UInt32(Sauce.shared.keyCode(for: .v)),
            UInt32(cmdKey | optionKey),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
    }
}

private func fourCharCode(_ string: String) -> OSType {
    string.unicodeScalars.reduce(0) { result, scalar in
        (result << 8) + scalar.value
    }
}
