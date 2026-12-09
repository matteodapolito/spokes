import AppKit
import ApplicationServices
import SpokesCore

/// Describes the frontmost app and its focused window title.
@MainActor
public final class FrontmostContextProvider: ContextProviding {
    public init() {}

    public func currentContext() -> AppContext {
        guard let app = NSWorkspace.shared.frontmostApplication else { return .unknown }
        return AppContext(
            appName: app.localizedName,
            bundleIdentifier: app.bundleIdentifier,
            processIdentifier: app.processIdentifier,
            windowTitle: Self.focusedWindowTitle(pid: app.processIdentifier)
        )
    }

    private static func focusedWindowTitle(pid: pid_t) -> String? {
        // Never ask ourselves through Accessibility from the main thread: it blocks.
        if pid == ProcessInfo.processInfo.processIdentifier { return NSApp.keyWindow?.title }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.3)
        var window: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &window) == .success,
            let window, CFGetTypeID(window) == AXUIElementGetTypeID()
        else { return nil }
        var title: CFTypeRef?
        let element = window as! AXUIElement  // safe: the type id was checked above
        AXUIElementCopyAttributeValue(element, kAXTitleAttribute as CFString, &title)
        guard let title = title as? String, !title.isEmpty else { return nil }
        return title
    }
}
