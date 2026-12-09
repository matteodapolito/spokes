import SpokesCore
import SpokesDesignSystem
import SwiftUI

@main
struct SpokesApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra {
            MenuBarContent(router: delegate.router, updates: delegate.environment.updates)
        } label: {
            Image(systemName: "circle.grid.cross")
                .accessibilityLabel("Spokes")
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let environment = AppEnvironment()
    lazy var router = WindowRouter(environment: environment)
    private lazy var coordinator = AppCoordinator(environment: environment, windows: router)

    func applicationDidFinishLaunching(_ notification: Notification) {
        coordinator.start()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        router.showSettings()
        return false
    }
}

private struct MenuBarContent: View {
    let router: WindowRouter
    let updates: AppUpdating

    var body: some View {
        if let version = updates.pendingUpdateVersion {
            Button("Install Spokes \(version)…") { updates.checkForUpdates() }
            Divider()
        }
        Button("Settings…") { router.showSettings() }
            .keyboardShortcut(",")
        Button("Show Welcome…") { router.showOnboarding() }
        if updates.isAvailable {
            Button("Check for Updates…") { updates.checkForUpdates() }
                .disabled(!updates.canCheckForUpdates)
        }
        Divider()
        Button("Quit Spokes") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
