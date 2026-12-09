import AppKit
import SpokesCore
import SwiftUI

/// A borderless panel that never activates Spokes, so the app underneath keeps its focus and
/// its selection (AGENTS.md: "Never block the frontmost app").
final class WheelPanel: NSPanel {
    init(contentView: NSView) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: WheelView.size, height: WheelView.size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        self.contentView = contentView
        isFloatingPanel = true
        level = .popUpMenu
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
    }

    // Key, so the wheel receives Esc, Return, arrows and digits without activating the app.
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func resignKey() {
        super.resignKey()
        onResignKey?()
    }

    var onResignKey: (() -> Void)?
}

/// The trackpad's haptic engine (Force Touch trackpads; a no-op elsewhere).
@MainActor
public final class TrackpadHaptics: HapticPerforming {
    public init() {}

    public func tick() {
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }
}

/// Shows the wheel at a point and reports what the user picks.
@MainActor
public final class WheelPresenter {
    public let model = WheelModel()
    private lazy var panel: WheelPanel = {
        let hosting = NSHostingView(rootView: WheelView(model: model))
        hosting.sizingOptions = []
        let panel = WheelPanel(contentView: hosting)
        panel.onResignKey = { [weak self] in self?.handleResignKey() }
        return panel
    }()

    public var onSelect: ((WheelItem) -> Void)? {
        get { model.onSelect }
        set { model.onSelect = newValue }
    }

    public var onResult: ((ResultCommand) -> Void)? {
        get { model.onResult }
        set { model.onResult = newValue }
    }

    /// The setup's answers, keyed by question.
    public var onSetupFinished: (([String: String]) -> Void)? {
        get { model.onSetupFinished }
        set { model.onSetupFinished = newValue }
    }

    /// The user is done speaking (Return, the Done button, or the trigger again).
    public var onFinishListening: (() -> Void)? {
        get { model.onFinishListening }
        set { model.onFinishListening = newValue }
    }

    public var phase: WheelPhase { model.phase }

    public var onDismiss: (() -> Void)?
    /// Whether moving between spokes taps the trackpad (Settings › General).
    public var hapticsEnabled = true
    private let haptics: HapticPerforming

    public init(haptics: HapticPerforming = TrackpadHaptics()) {
        self.haptics = haptics
        model.onCancel = { [weak self] in self?.dismiss() }
        model.onHighlightChange = { [weak self] in
            guard let self, self.hapticsEnabled else { return }
            self.haptics.tick()
        }
    }

    public var isVisible: Bool { panel.isVisible }

    /// Open the wheel centred on `location` (screen coordinates), kept fully on screen.
    public func show(items: [WheelItem], contextLabel: String?, at location: CGPoint) {
        Log.wheel.notice("Showing the wheel with \(items.count) spokes")
        model.items = Array(items.prefix(SpokesConfiguration.maxSpokes))
        model.contextLabel = contextLabel
        model.resetHighlight()
        model.phase = .choosing
        panel.setFrameOrigin(Self.origin(centeredAt: location, size: WheelView.size))
        panel.orderFrontRegardless()
        panel.makeKey()
        Log.wheel.debug("Wheel shown with \(items.count) spokes")
    }

    public func update(_ phase: WheelPhase) {
        model.phase = phase
    }

    /// Show a short message, then close.
    public func flash(symbol: String, text: String, for duration: Duration = .seconds(1.4)) {
        model.phase = .message(symbol: symbol, text: text)
        if !panel.isVisible {
            panel.setFrameOrigin(Self.origin(centeredAt: NSEvent.mouseLocation, size: WheelView.size))
            panel.orderFrontRegardless()
        }
        Task { [weak self] in
            try? await Task.sleep(for: duration)
            if case .message = self?.model.phase { self?.dismiss() }
        }
    }

    public func dismiss() {
        guard panel.isVisible else { return }
        panel.orderOut(nil)
        model.phase = .choosing
        onDismiss?()
    }

    private func handleResignKey() {
        // Clicking elsewhere closes the wheel, but never while listening or while a result is
        // on its way.
        switch model.phase {
        case .choosing, .setup: dismiss()
        case .listening, .working, .result, .message: break
        }
    }

    static func origin(centeredAt point: CGPoint, size: CGFloat) -> CGPoint {
        let screen = NSScreen.screens.first { NSMouseInRect(point, $0.frame, false) } ?? NSScreen.main
        var origin = CGPoint(x: point.x - size / 2, y: point.y - size / 2)
        if let frame = screen?.visibleFrame {
            origin.x = min(max(origin.x, frame.minX), frame.maxX - size)
            origin.y = min(max(origin.y, frame.minY), frame.maxY - size)
        }
        return origin
    }
}
