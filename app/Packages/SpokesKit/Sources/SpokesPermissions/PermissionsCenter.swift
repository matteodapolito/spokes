import AppKit
import ApplicationServices
import Observation
import SpokesCore

/// The one permission Spokes needs: Accessibility (event taps, reading and pasting text).
/// Polled while someone is waiting for it, so the UI moves on by itself once granted.
@MainActor
@Observable
public final class PermissionsCenter {
    public private(set) var isAccessibilityGranted: Bool
    /// Called when Accessibility flips to granted (e.g. to restart the triggers).
    public var onGranted: (() -> Void)?

    private var pollTask: Task<Void, Never>?

    public init() {
        isAccessibilityGranted = AXIsProcessTrusted()
    }

    /// Show the system prompt (first time) and open the right pane of System Settings.
    public func requestAccessibility() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        isAccessibilityGranted = AXIsProcessTrustedWithOptions(options)
        if !isAccessibilityGranted { openAccessibilitySettings() }
        startPolling()
    }

    public func openAccessibilitySettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }

    /// Opens Privacy › Microphone, for voice actions.
    public func openMicrophoneSettings() {
        NSWorkspace.shared.open(
            URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")!)
    }

    /// Opens Trackpad settings, where the user can move Look Up off force click or three fingers.
    public func openTrackpadSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Trackpad-Settings.extension")!)
    }

    public func startPolling() {
        guard pollTask == nil else { return }
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self else { return }
                let granted = AXIsProcessTrusted()
                if granted != self.isAccessibilityGranted {
                    self.isAccessibilityGranted = granted
                    if granted {
                        Log.app.info("Accessibility granted")
                        self.onGranted?()
                    }
                }
                if granted { self.stopPolling() }
            }
        }
    }

    public func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }
}
