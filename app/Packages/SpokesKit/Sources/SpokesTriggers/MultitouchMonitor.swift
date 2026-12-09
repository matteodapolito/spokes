import CoreGraphics
import Foundation
import SpokesCore

// Raw trackpad contacts through the private MultitouchSupport framework.
// Loaded at runtime with dlopen: if a macOS update moves or changes it, `start()` throws and
// the multitouch triggers report themselves unavailable instead of crashing.

struct MTPoint {
    var x: Float
    var y: Float
}

struct MTVector {
    var position: MTPoint
    var velocity: MTPoint
}

/// One contact, laid out exactly as the framework's C struct (96 bytes, see the tests).
struct MTFinger {
    var frame: Int32
    var timestamp: Double
    var identifier: Int32
    var state: Int32
    var unknown1: Int32
    var unknown2: Int32
    var normalized: MTVector
    var size: Float
    var unknown3: Int32
    var angle: Float
    var majorAxis: Float
    var minorAxis: Float
    var millimeters: MTVector
    var unknown4: (Int32, Int32)
    var unknown5: Float
}

typealias MTDeviceRef = UnsafeMutableRawPointer
typealias MTContactCallback = @convention(c) (Int32, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32
private typealias MTDeviceCreateList = @convention(c) () -> Unmanaged<CFMutableArray>?
private typealias MTRegisterCallback = @convention(c) (MTDeviceRef, MTContactCallback) -> Void
private typealias MTDeviceStart = @convention(c) (MTDeviceRef, Int32) -> Void
private typealias MTDeviceStop = @convention(c) (MTDeviceRef) -> Void

private let contactCallback: MTContactCallback = { _, data, count, timestamp, _ in
    MultitouchMonitor.shared.receive(data: data, count: Int(count), timestamp: timestamp)
    return 0
}

/// Shared by every multitouch trigger. Contact frames arrive on a framework thread; listeners
/// are called there and must hop to the main actor themselves.
public final class MultitouchMonitor: @unchecked Sendable {
    // @unchecked: all mutable state is guarded by `lock`.
    public static let shared = MultitouchMonitor()

    public typealias Listener = @Sendable (TapRecognizer.Frame) -> Void

    private static let frameworkPath = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"

    private let lock = NSLock()
    private var devices: [MTDeviceRef] = []
    private var listeners: [UUID: Listener] = [:]
    private var users = 0
    private var fingerCount = 0

    private init() {}

    public var currentFingerCount: Int {
        lock.withLock { fingerCount }
    }

    /// Start reading contacts (reference-counted across triggers).
    public func start() throws {
        try lock.withLock {
            users += 1
            guard devices.isEmpty else { return }
            do {
                devices = try Self.startDevices()
            } catch {
                users -= 1
                throw error
            }
        }
    }

    public func stop() {
        lock.withLock {
            users = max(0, users - 1)
            guard users == 0 else { return }
            if let handle = dlopen(Self.frameworkPath, RTLD_LAZY),
                let symbol = dlsym(handle, "MTDeviceStop")
            {
                let stopDevice = unsafeBitCast(symbol, to: MTDeviceStop.self)
                devices.forEach(stopDevice)
            }
            devices = []
            fingerCount = 0
        }
    }

    @discardableResult
    public func addListener(_ listener: @escaping Listener) -> UUID {
        let id = UUID()
        lock.withLock { listeners[id] = listener }
        return id
    }

    public func removeListener(_ id: UUID) {
        lock.withLock { _ = listeners.removeValue(forKey: id) }
    }

    fileprivate func receive(data: UnsafeMutableRawPointer?, count: Int, timestamp: Double) {
        var centroid = CGPoint.zero
        if let data, count > 0 {
            let fingers = data.bindMemory(to: MTFinger.self, capacity: count)
            for index in 0..<count {
                centroid.x += CGFloat(fingers[index].normalized.position.x)
                centroid.y += CGFloat(fingers[index].normalized.position.y)
            }
            centroid.x /= CGFloat(count)
            centroid.y /= CGFloat(count)
        }
        let frame = TapRecognizer.Frame(timestamp: timestamp, fingerCount: count, centroid: centroid)
        let current = lock.withLock {
            fingerCount = count
            return Array(listeners.values)
        }
        current.forEach { $0(frame) }
    }

    private static func startDevices() throws -> [MTDeviceRef] {
        guard let handle = dlopen(frameworkPath, RTLD_LAZY),
            let createList = dlsym(handle, "MTDeviceCreateList"),
            let register = dlsym(handle, "MTRegisterContactFrameCallback"),
            let start = dlsym(handle, "MTDeviceStart")
        else {
            Log.triggers.error("MultitouchSupport could not be loaded")
            throw TriggerError.multitouchUnavailable
        }
        let createDeviceList = unsafeBitCast(createList, to: MTDeviceCreateList.self)
        let registerCallback = unsafeBitCast(register, to: MTRegisterCallback.self)
        let startDevice = unsafeBitCast(start, to: MTDeviceStart.self)

        guard let list = createDeviceList()?.takeUnretainedValue() else {
            throw TriggerError.multitouchUnavailable
        }
        let devices: [MTDeviceRef] = (0..<CFArrayGetCount(list)).compactMap { index in
            guard let pointer = CFArrayGetValueAtIndex(list, index) else { return nil }
            return MTDeviceRef(mutating: pointer)
        }
        guard !devices.isEmpty else { throw TriggerError.multitouchUnavailable }
        for device in devices {
            registerCallback(device, contactCallback)
            startDevice(device, 0)
        }
        return devices
    }
}

/// N-finger tap anywhere on the trackpad.
@MainActor
public final class MultiFingerTapTrigger: TriggerSource {
    public let kind: TriggerKind
    public var onTrigger: ((TriggerEvent) -> Void)?
    private let monitor: MultitouchMonitor
    private let recognizer: RecognizerBox
    private var listener: UUID?

    public init(kind: TriggerKind, fingers: Int, monitor: MultitouchMonitor = .shared) {
        self.kind = kind
        self.monitor = monitor
        self.recognizer = RecognizerBox(TapRecognizer(fingers: fingers))
    }

    public func start() throws {
        try monitor.start()
        let recognizer = self.recognizer
        let kind = self.kind
        listener = monitor.addListener { [weak self] frame in
            guard recognizer.process(frame) else { return }
            Task { @MainActor in
                self?.onTrigger?(.atPointer(kind))
            }
        }
    }

    public func stop() {
        if let listener { monitor.removeListener(listener) }
        listener = nil
        monitor.stop()
    }
}

/// Holds a recogniser that is fed from the framework thread.
private final class RecognizerBox: @unchecked Sendable {
    // @unchecked: `recognizer` is only touched under `lock`.
    private let lock = NSLock()
    private var recognizer: TapRecognizer

    init(_ recognizer: TapRecognizer) {
        self.recognizer = recognizer
    }

    func process(_ frame: TapRecognizer.Frame) -> Bool {
        lock.withLock { recognizer.process(frame) }
    }
}
