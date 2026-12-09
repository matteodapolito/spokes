import AppKit
import CoreGraphics
import SpokesCore

/// A global `CGEventTap` on the main run loop. The handler decides, per event, whether the
/// frontmost app still receives it. Creating it needs Accessibility.
@MainActor
final class EventTap {
    enum Disposition {
        case pass
        case swallow
    }

    typealias Handler = @MainActor (CGEventType, CGEvent) -> Disposition

    /// `NSEvent.EventType.pressure` (force touch stages) has no `CGEventType` case.
    static let pressureEventType: UInt32 = 34

    private let mask: CGEventMask
    private let handler: Handler
    private var machPort: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    init(types: [UInt32], handler: @escaping Handler) {
        self.mask = types.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << CGEventMask($1)) }
        self.handler = handler
    }

    var isRunning: Bool { machPort != nil }

    func start() throws {
        guard machPort == nil else { return }
        let callback: CGEventTapCallBack = { _, type, event, userInfo in
            guard let userInfo else { return Unmanaged.passUnretained(event) }
            let tap = Unmanaged<EventTap>.fromOpaque(userInfo).takeUnretainedValue()
            // The tap's source is on the main run loop, so this runs on the main thread.
            let disposition = MainActor.assumeIsolated { tap.handle(type: type, event: event) }
            return disposition == .swallow ? nil : Unmanaged.passUnretained(event)
        }
        guard
            let port = CGEvent.tapCreate(
                tap: .cgSessionEventTap,
                place: .headInsertEventTap,
                options: .defaultTap,
                eventsOfInterest: mask,
                callback: callback,
                userInfo: Unmanaged.passUnretained(self).toOpaque()
            )
        else {
            throw TriggerError.eventTapUnavailable
        }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        machPort = port
        runLoopSource = source
    }

    func stop() {
        if let port = machPort {
            CGEvent.tapEnable(tap: port, enable: false)
            CFMachPortInvalidate(port)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        machPort = nil
        runLoopSource = nil
    }

    private func handle(type: CGEventType, event: CGEvent) -> Disposition {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            // The system disables slow or interrupted taps; turn ours back on.
            if let port = machPort { CGEvent.tapEnable(tap: port, enable: true) }
            Log.triggers.notice("Event tap re-enabled after \(type.rawValue)")
            return .pass
        default:
            return handler(type, event)
        }
    }
}
