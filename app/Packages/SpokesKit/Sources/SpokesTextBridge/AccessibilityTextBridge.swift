import AppKit
import ApplicationServices
import SpokesCore

/// Reads the selection through Accessibility first, then by borrowing the clipboard (⌘C);
/// writes by pasting (⌘V), the one method every app honours. The user's clipboard is always
/// put back.
@MainActor
public final class AccessibilityTextBridge: TextBridging {
    private let pasteboard: NSPasteboard
    /// How long to wait for an app to answer ⌘C.
    private let copyTimeout: Duration = .milliseconds(350)
    /// How long the pasted text stays on the clipboard before we restore it.
    private let pasteSettleDelay: Duration = .milliseconds(450)
    /// Electron apps (Slack, Notion, VS Code...) expose their text only after being asked to.
    private var enabledManualAccessibility: Set<pid_t> = []
    /// Where the last selection we read was. A force click starts as a normal click, so when
    /// the finger lifts the app moves the caret; we put the selection back before pasting.
    private var anchor: SelectionAnchor?

    private enum SelectionAnchor {
        case accessibility(element: AXUIElement, range: AXValue, pid: pid_t)
        case ownTextView(WeakTextView, NSRange)
    }

    private struct WeakTextView {
        weak var view: NSTextView?
    }

    public init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    // MARK: - Reading

    public func readSelection(in context: AppContext) async -> TextSelection? {
        anchor = nil
        if Self.isSpokesFrontmost {
            guard let textView = Self.ownTextView(), let text = Self.ownSelection() else { return nil }
            anchor = .ownTextView(WeakTextView(view: textView), textView.selectedRange())
            return TextSelection(text: text, source: .accessibility)
        }
        if let pid = context.processIdentifier { enableManualAccessibilityIfNeeded(pid: pid) }
        let focused = Self.focusedElement()
        // Remember where the selection is, even when its text has to come from the clipboard.
        if let focused, let range = focused.rangeAttribute(kAXSelectedTextRangeAttribute), range.length > 0,
            let pid = focused.pid
        {
            anchor = .accessibility(element: focused, range: range, pid: pid)
        }
        if let focused, let text: String = focused.attribute(kAXSelectedTextAttribute), !text.isEmpty {
            Log.text.notice("Selection read via Accessibility (anchor: \(self.anchor != nil, privacy: .public))")
            return TextSelection(text: text, source: .accessibility)
        }
        if let text = await selectedTextViaClipboard(), !text.isEmpty {
            Log.text.notice("Selection read via the clipboard (anchor: \(self.anchor != nil, privacy: .public))")
            return TextSelection(text: text, source: .clipboard)
        }
        return nil
    }

    /// A fast, synchronous check used to gate force click. Accessibility only, no clipboard.
    public func hasAccessibilitySelection() -> Bool {
        if Self.isSpokesFrontmost { return !(Self.ownSelection() ?? "").isEmpty }
        return !(selectedTextViaAccessibility(pid: nil) ?? "").isEmpty
    }

    /// Asking our own process through Accessibility from the main thread blocks until it times
    /// out (and macOS then disables our event taps), so Spokes' own windows (onboarding's
    /// practice field) are read directly.
    static var isSpokesFrontmost: Bool {
        NSWorkspace.shared.frontmostApplication?.processIdentifier == ProcessInfo.processInfo.processIdentifier
    }

    static func ownTextView() -> NSTextView? {
        NSApp.keyWindow?.firstResponder as? NSTextView
    }

    static func ownSelection() -> String? {
        guard let textView = ownTextView() else { return nil }
        let range = textView.selectedRange()
        guard range.length > 0 else { return nil }
        return (textView.string as NSString).substring(with: range)
    }

    /// Cap every Accessibility call so a busy app can't stall Spokes (or its event taps).
    private static let messagingTimeout: Float = 0.3

    private func selectedTextViaAccessibility(pid: pid_t?) -> String? {
        if let pid { enableManualAccessibilityIfNeeded(pid: pid) }
        return Self.focusedElement()?.attribute(kAXSelectedTextAttribute)
    }

    private static func focusedElement() -> AXUIElement? {
        let systemWide = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(systemWide, messagingTimeout)
        guard let focused: AXUIElement = systemWide.attribute(kAXFocusedUIElementAttribute) else { return nil }
        AXUIElementSetMessagingTimeout(focused, messagingTimeout)
        return focused
    }

    private func enableManualAccessibilityIfNeeded(pid: pid_t) {
        guard !enabledManualAccessibility.contains(pid) else { return }
        enabledManualAccessibility.insert(pid)
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
    }

    private func selectedTextViaClipboard() async -> String? {
        let snapshot = PasteboardSnapshot(pasteboard)
        let changeCount = pasteboard.changeCount
        KeystrokePoster.post(KeystrokePoster.keyC)

        let deadline = ContinuousClock.now + copyTimeout
        while pasteboard.changeCount == changeCount, ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(15))
        }
        let copied = pasteboard.changeCount != changeCount ? pasteboard.string(forType: .string) : nil
        snapshot.restore(to: pasteboard)
        return copied
    }

    // MARK: - Writing

    public func replaceSelection(with text: String, in context: AppContext) async throws {
        try await paste(text, into: context)
    }

    public func insert(_ text: String, in context: AppContext) async throws {
        try await paste(text, into: context)
    }

    public func copy(_ text: String) {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    /// Put the selection back now, e.g. right after the force click's finger lifts and the app
    /// moved the caret, so the user keeps seeing what they selected. Keeps the anchor.
    public func reassertSelection() {
        guard case .accessibility(let element, let range, _) = anchor else { return }
        AXUIElementSetAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, range)
    }

    private func paste(_ text: String, into context: AppContext) async throws {
        guard AXIsProcessTrusted() else { throw SpokesError.permissionMissing }
        if let pid = context.processIdentifier, let app = NSRunningApplication(processIdentifier: pid), !app.isActive {
            app.activate()
        }
        await waitForFocus(in: context)
        await restoreSelection(in: context)
        let snapshot = PasteboardSnapshot(pasteboard)
        copy(text)
        KeystrokePoster.post(KeystrokePoster.keyV)
        try? await Task.sleep(for: pasteSettleDelay)
        snapshot.restore(to: pasteboard)
    }

    /// Wait until the app's text field has the keyboard focus again (our wheel had it). An app
    /// that gets its focus back restores its own selection, the caret where the click landed,
    /// which would undo ours; so ours goes in after.
    private func waitForFocus(in context: AppContext) async {
        guard case .accessibility(let element, _, _) = anchor else { return }
        let deadline = ContinuousClock.now + .milliseconds(500)
        while ContinuousClock.now < deadline {
            // Never ask while one of our windows is key: that query would reach our own
            // process and block the main thread.
            if NSApp.keyWindow == nil, !Self.isSpokesFrontmost, let focused = Self.focusedElement(),
                CFEqual(focused, element)
            {
                break
            }
            try? await Task.sleep(for: .milliseconds(20))
        }
        // Let the app finish handling the focus change before we set the range.
        try? await Task.sleep(for: .milliseconds(40))
    }

    /// Put back the selection read when the wheel opened, so the paste replaces it instead of
    /// landing where the click left the caret. Checked and retried, since some apps apply it
    /// late or not at all.
    private func restoreSelection(in context: AppContext) async {
        defer { anchor = nil }
        switch anchor {
        case .accessibility(let element, let range, let pid) where pid == context.processIdentifier:
            for attempt in 1...4 {
                let result = AXUIElementSetAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, range)
                try? await Task.sleep(for: .milliseconds(30))
                if result == .success, element.rangeAttribute(kAXSelectedTextRangeAttribute)?.range == range.range {
                    Log.text.notice("Selection restored (attempt \(attempt))")
                    return
                }
            }
            Log.text.notice("Could not restore the selection; the app keeps its caret")
        case .ownTextView(let weak, let range):
            guard let view = weak.view, NSMaxRange(range) <= (view.string as NSString).length else { return }
            view.setSelectedRange(range)
        default:
            break
        }
    }
}

extension AXValue {
    /// The CFRange inside a range-typed value.
    var range: CFRange? {
        var range = CFRange()
        return AXValueGetValue(self, .cfRange, &range) ? range : nil
    }

    var length: Int { range?.length ?? 0 }
}

extension CFRange: @retroactive Equatable {
    public static func == (lhs: CFRange, rhs: CFRange) -> Bool {
        lhs.location == rhs.location && lhs.length == rhs.length
    }
}

extension AXUIElement {
    func attribute<T>(_ name: String) -> T? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(self, name as CFString, &value) == .success else { return nil }
        return value as? T
    }

    /// A CFRange-typed `AXValue`, e.g. `kAXSelectedTextRangeAttribute`.
    func rangeAttribute(_ name: String) -> AXValue? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(self, name as CFString, &value) == .success, let value,
            CFGetTypeID(value) == AXValueGetTypeID()
        else { return nil }
        let axValue = value as! AXValue  // safe: the type id was checked above
        return AXValueGetType(axValue) == .cfRange ? axValue : nil
    }

    var pid: pid_t? {
        var pid: pid_t = 0
        return AXUIElementGetPid(self, &pid) == .success ? pid : nil
    }
}
