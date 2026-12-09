import AppKit
import SpokesCore
import SpokesIntelligence
import SpokesOnboarding
import SpokesSettings
import SwiftUI

/// Opens the app's few windows. Spokes is a menu bar app (LSUIElement), so each window
/// activates the app while it is open.
@MainActor
final class WindowRouter {
    private let environment: AppEnvironment
    private var onboarding: NSWindow?
    private var settings: NSWindow?

    init(environment: AppEnvironment) {
        self.environment = environment
    }

    func showOnboarding() {
        let view = OnboardingView(isMultitouchAvailable: environment.isMultitouchAvailable) { [weak self] in
            guard let self else { return }
            environment.configuration.update { $0.hasCompletedOnboarding = true }
            onboarding?.close()
            onboarding = nil
        }
        onboarding = present(
            view, title: "Welcome to Spokes", existing: onboarding, style: [.titled, .closable, .fullSizeContentView])
    }

    func showSettings(_ pane: SettingsView.Pane? = nil) {
        if let pane { SettingsView.select(pane) }
        let view = SettingsView(
            isMultitouchAvailable: environment.isMultitouchAvailable, updates: environment.updates)
        settings = present(view, title: "Spokes Settings", existing: settings, style: [.titled, .closable])
    }

    private func present(
        _ view: some View, title: LocalizedStringResource, existing: NSWindow?, style: NSWindow.StyleMask
    ) -> NSWindow {
        if let existing, existing.isVisible {
            activate(existing)
            return existing
        }
        let root =
            view
            .environment(environment.configuration)
            .environment(environment.permissions)
            .environment(environment.ai)
        let window = NSWindow(contentViewController: NSHostingController(rootView: root))
        window.title = String(localized: title)
        window.styleMask = style
        window.titlebarAppearsTransparent = style.contains(.fullSizeContentView)
        window.isReleasedWhenClosed = false
        window.center()
        activate(window)
        return window
    }

    private func activate(_ window: NSWindow) {
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }
}
