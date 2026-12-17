import Carbon
import Foundation

private func aiUsageHotKeyHandler(
    _ nextHandler: EventHandlerCallRef?,
    _ event: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    DispatchQueue.main.async {
        Task { @MainActor in
            GlobalHotKeyManager.invokeCallback()
        }
    }
    return noErr
}

@MainActor
final class GlobalHotKeyManager {
    private static var activeCallback: (() -> Void)?

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?

    static func invokeCallback() {
        activeCallback?()
    }

    func setEnabled(_ enabled: Bool, onTrigger: @escaping () -> Void) {
        if enabled {
            Self.activeCallback = onTrigger
            registerIfNeeded()
        } else {
            unregister()
            Self.activeCallback = nil
        }
    }

    private func registerIfNeeded() {
        if handlerRef == nil {
            var eventType = EventTypeSpec(
                eventClass: OSType(kEventClassKeyboard),
                eventKind: UInt32(kEventHotKeyPressed)
            )
            var installedHandler: EventHandlerRef?
            let status = InstallEventHandler(
                GetApplicationEventTarget(),
                aiUsageHotKeyHandler,
                1,
                &eventType,
                nil,
                &installedHandler
            )
            if status == noErr {
                handlerRef = installedHandler
            }
        }

        if hotKeyRef == nil {
            let hotKeyID = EventHotKeyID(signature: OSType(0x41495553), id: 1) // 'AIUS'
            var createdRef: EventHotKeyRef?
            let status = RegisterEventHotKey(
                UInt32(kVK_ANSI_U),
                UInt32(optionKey | shiftKey),
                hotKeyID,
                GetApplicationEventTarget(),
                0,
                &createdRef
            )
            if status == noErr {
                hotKeyRef = createdRef
            }
        }
    }

    private func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let handlerRef {
            RemoveEventHandler(handlerRef)
            self.handlerRef = nil
        }
    }
}
