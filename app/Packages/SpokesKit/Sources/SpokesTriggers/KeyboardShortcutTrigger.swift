import Carbon.HIToolbox
import SpokesCore

/// A global hotkey through Carbon's RegisterEventHotKey: no permission needed.
@MainActor
public final class KeyboardShortcutTrigger: TriggerSource {
    public let kind = TriggerKind.keyboardShortcut
    public var onTrigger: ((TriggerEvent) -> Void)?
    private let shortcut: KeyboardShortcut
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?

    /// "SPKS": identifies our hotkey in the shared application event target.
    private static let signature = OSType(0x5350_4B53)

    public init(shortcut: KeyboardShortcut) {
        self.shortcut = shortcut
    }

    public func start() throws {
        guard hotKey == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let callback: EventHandlerUPP = { _, _, userData in
            guard let userData else { return OSStatus(eventNotHandledErr) }
            let trigger = Unmanaged<KeyboardShortcutTrigger>.fromOpaque(userData).takeUnretainedValue()
            // Carbon delivers hotkeys on the main thread.
            MainActor.assumeIsolated { trigger.onTrigger?(.atPointer(trigger.kind)) }
            return noErr
        }
        let installed = InstallEventHandler(
            GetApplicationEventTarget(), callback, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler
        )
        let registered = RegisterEventHotKey(
            shortcut.keyCode,
            shortcut.carbonModifiers,
            EventHotKeyID(signature: Self.signature, id: 1),
            GetApplicationEventTarget(),
            0,
            &hotKey
        )
        guard installed == noErr, registered == noErr else {
            stop()
            throw TriggerError.shortcutUnavailable
        }
    }

    public func stop() {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        if let handler { RemoveEventHandler(handler) }
        hotKey = nil
        handler = nil
    }
}
