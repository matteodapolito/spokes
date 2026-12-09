import Observation
import SpokesCore

/// Runs the triggers the user enabled and reports which ones could not start.
@MainActor
@Observable
public final class TriggerCoordinator {
    /// Triggers that failed to start, and why (shown in Settings and onboarding).
    public private(set) var failures: [TriggerKind: TriggerError] = [:]
    public var onTrigger: ((TriggerEvent) -> Void)?
    /// Asked on every force click when `forceClickNeedsSelection` is on: is text selected?
    public var hasSelection: (() -> Bool)?
    /// The finger lifted after a force click opened the wheel.
    public var onForceClickEnded: (() -> Void)?

    private var sources: [TriggerSource] = []
    private var settings: TriggerSettings?

    public init() {}

    /// (Re)start the sources for these settings. Call again after a permission is granted.
    public func apply(_ settings: TriggerSettings) {
        stopAll()
        self.settings = settings
        var failures: [TriggerKind: TriggerError] = [:]
        for kind in TriggerKind.allCases where settings.enabled.contains(kind) {
            let source = Self.makeSource(kind, settings: settings)
            if let forceClick = source as? ForceClickTrigger, settings.forceClickNeedsSelection {
                forceClick.gate = { [weak self] in self?.hasSelection?() ?? true }
            }
            source.onTrigger = { [weak self] event in self?.onTrigger?(event) }
            (source as? ForceClickTrigger)?.onPressEnded = { [weak self] in self?.onForceClickEnded?() }
            do {
                try source.start()
                sources.append(source)
                Log.triggers.notice("Trigger \(kind.rawValue, privacy: .public) started")
            } catch let error as TriggerError {
                failures[kind] = error
                Log.triggers.error(
                    "Trigger \(kind.rawValue, privacy: .public) unavailable: \(String(describing: error))")
            } catch {
                failures[kind] = .eventTapUnavailable
            }
        }
        self.failures = failures
    }

    /// Retry after the user granted a permission.
    public func restart() {
        if let settings { apply(settings) }
    }

    public func stopAll() {
        sources.forEach { $0.stop() }
        sources = []
    }

    /// Whether the trackpad multitouch triggers can run on this Mac.
    public static var isMultitouchAvailable: Bool {
        do {
            try MultitouchMonitor.shared.start()
            MultitouchMonitor.shared.stop()
            return true
        } catch {
            return false
        }
    }

    private static func makeSource(_ kind: TriggerKind, settings: TriggerSettings) -> TriggerSource {
        switch kind {
        case .forceClick: ForceClickTrigger()
        case .threeFingerTap: MultiFingerTapTrigger(kind: kind, fingers: 3)
        case .fourFingerTap: MultiFingerTapTrigger(kind: kind, fingers: 4)
        case .threeFingerClick: MultiFingerClickTrigger(fingers: 3)
        case .keyboardShortcut: KeyboardShortcutTrigger(shortcut: settings.shortcut)
        case .optionClick: ModifierClickTrigger()
        }
    }
}
