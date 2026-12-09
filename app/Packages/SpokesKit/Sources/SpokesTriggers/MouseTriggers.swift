import AppKit
import CoreGraphics
import SpokesCore

/// Force click: a deep press on the trackpad (pressure stage 2). Once it fires, the rest of
/// the press is swallowed so the app underneath does not also run Look Up: the pressure
/// events, and the Look Up and gesture events macOS sends alongside them.
@MainActor
public final class ForceClickTrigger: TriggerSource {
    public let kind = TriggerKind.forceClick
    public var onTrigger: ((TriggerEvent) -> Void)?
    /// When set and false, the press passes through untouched (Look Up keeps working).
    public var gate: (() -> Bool)?
    /// The finger lifted after a force click that opened the wheel. The app has just turned
    /// that click into a caret, so the selection can be put back.
    public var onPressEnded: (() -> Void)?
    private var swallowingPress = false
    private var lastStage = 0

    /// `NSEvent.EventType` raw values with no `CGEventType` case.
    static let gestureEventType: UInt32 = 29
    static let quickLookEventType: UInt32 = 33

    private lazy var tap = EventTap(
        types: [
            EventTap.pressureEventType, Self.gestureEventType, Self.quickLookEventType,
            CGEventType.leftMouseUp.rawValue,
        ]
    ) { [unowned self] type, event in
        self.handle(type: type, event: event)
    }

    public init() {}

    public func start() throws { try tap.start() }
    public func stop() { tap.stop() }

    private func handle(type: CGEventType, event: CGEvent) -> EventTap.Disposition {
        switch type.rawValue {
        case CGEventType.leftMouseUp.rawValue:
            let opened = swallowingPress
            swallowingPress = false
            lastStage = 0
            if opened {
                Task { @MainActor [weak self] in
                    // After the app has handled this mouse-up.
                    try? await Task.sleep(for: .milliseconds(30))
                    self?.onPressEnded?()
                }
            }
            return .pass
        case Self.quickLookEventType:
            if swallowingPress { Log.triggers.notice("Force click: swallowed Look Up") }
            return swallowingPress ? .swallow : .pass
        case EventTap.pressureEventType, Self.gestureEventType:
            // Pressure can arrive as its own event type or inside a gesture event.
            guard let nsEvent = NSEvent(cgEvent: event), nsEvent.type == .pressure else {
                return swallowingPress ? .swallow : .pass
            }
            return handlePressure(stage: nsEvent.stage, via: type.rawValue)
        default:
            return .pass
        }
    }

    private func handlePressure(stage: Int, via type: UInt32) -> EventTap.Disposition {
        if stage != lastStage {
            Log.triggers.debug("Force click: stage \(stage) (event type \(type))")
            lastStage = stage
        }
        if swallowingPress { return .swallow }
        guard stage >= 2 else { return .pass }
        guard gate?() ?? true else {
            Log.triggers.notice("Force click ignored: no selected text")
            return .pass
        }
        swallowingPress = true
        Log.triggers.notice("Force click: opening the wheel")
        onTrigger?(TriggerEvent(kind: kind, location: NSEvent.mouseLocation))
        return .swallow
    }
}

/// A click with modifiers held (⌥ by default). The click never reaches the app underneath.
@MainActor
public final class ModifierClickTrigger: TriggerSource {
    public let kind: TriggerKind
    public var onTrigger: ((TriggerEvent) -> Void)?
    private let modifiers: CGEventFlags
    private var swallowNextMouseUp = false
    private lazy var tap = EventTap(
        types: [CGEventType.leftMouseDown.rawValue, CGEventType.leftMouseUp.rawValue]
    ) { [unowned self] type, event in
        self.handle(type: type, event: event)
    }

    public init(kind: TriggerKind = .optionClick, modifiers: CGEventFlags = .maskAlternate) {
        self.kind = kind
        self.modifiers = modifiers
    }

    public func start() throws { try tap.start() }
    public func stop() { tap.stop() }

    private func handle(type: CGEventType, event: CGEvent) -> EventTap.Disposition {
        let relevant: CGEventFlags = [.maskAlternate, .maskCommand, .maskControl, .maskShift]
        switch type {
        case .leftMouseDown where event.flags.intersection(relevant) == modifiers:
            swallowNextMouseUp = true
            onTrigger?(TriggerEvent(kind: kind, location: NSEvent.mouseLocation))
            return .swallow
        case .leftMouseUp where swallowNextMouseUp:
            swallowNextMouseUp = false
            return .swallow
        default:
            return .pass
        }
    }
}

/// A physical click while three fingers rest on the trackpad.
@MainActor
public final class MultiFingerClickTrigger: TriggerSource {
    public let kind = TriggerKind.threeFingerClick
    public var onTrigger: ((TriggerEvent) -> Void)?
    private let fingers: Int
    private let monitor: MultitouchMonitor
    private var swallowNextMouseUp = false
    private lazy var tap = EventTap(
        types: [CGEventType.leftMouseDown.rawValue, CGEventType.leftMouseUp.rawValue]
    ) { [unowned self] type, _ in
        self.handle(type: type)
    }

    public init(fingers: Int = 3, monitor: MultitouchMonitor = .shared) {
        self.fingers = fingers
        self.monitor = monitor
    }

    public func start() throws {
        try monitor.start()
        try tap.start()
    }

    public func stop() {
        tap.stop()
        monitor.stop()
    }

    private func handle(type: CGEventType) -> EventTap.Disposition {
        switch type {
        case .leftMouseDown where monitor.currentFingerCount >= fingers:
            swallowNextMouseUp = true
            onTrigger?(TriggerEvent(kind: kind, location: NSEvent.mouseLocation))
            return .swallow
        case .leftMouseUp where swallowNextMouseUp:
            swallowNextMouseUp = false
            return .swallow
        default:
            return .pass
        }
    }
}
