import AppKit
import SpokesCore

/// One way to open the wheel. Sources report through `onTrigger`; the coordinator decides.
@MainActor
public protocol TriggerSource: AnyObject {
    var kind: TriggerKind { get }
    var onTrigger: ((TriggerEvent) -> Void)? { get set }
    /// Throws `TriggerError` when the source cannot run (missing permission, no trackpad).
    func start() throws
    func stop()
}

public enum TriggerError: Error, Equatable {
    /// Creating a global event tap failed: Accessibility is not granted yet.
    case eventTapUnavailable
    /// The multitouch framework could not be loaded or there is no trackpad.
    case multitouchUnavailable
    case shortcutUnavailable
}

extension TriggerEvent {
    /// The current pointer location, for sources whose events carry none.
    @MainActor
    static func atPointer(_ kind: TriggerKind) -> TriggerEvent {
        TriggerEvent(kind: kind, location: NSEvent.mouseLocation)
    }
}
