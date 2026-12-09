import CoreGraphics
import Foundation

/// The gestures that can open the wheel. The user picks them in onboarding.
public enum TriggerKind: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case forceClick
    case threeFingerTap
    case fourFingerTap
    case threeFingerClick
    case keyboardShortcut
    case optionClick

    public var id: String { rawValue }

    /// Whether the trigger reads global mouse events, which needs Accessibility.
    public var needsEventTap: Bool {
        switch self {
        case .forceClick, .threeFingerClick, .optionClick: true
        case .threeFingerTap, .fourFingerTap, .keyboardShortcut: false
        }
    }

    public var usesMultitouch: Bool {
        switch self {
        case .threeFingerTap, .fourFingerTap, .threeFingerClick: true
        case .forceClick, .keyboardShortcut, .optionClick: false
        }
    }
}

/// A key combination for the keyboard trigger, in Carbon terms.
public struct KeyboardShortcut: Codable, Hashable, Sendable {
    public var keyCode: UInt32
    public var carbonModifiers: UInt32
    /// What to show, e.g. "⌥Space".
    public var display: String

    public init(keyCode: UInt32, carbonModifiers: UInt32, display: String) {
        self.keyCode = keyCode
        self.carbonModifiers = carbonModifiers
        self.display = display
    }

    /// ⌥Space.
    public static let optionSpace = KeyboardShortcut(keyCode: 49, carbonModifiers: 0x0800, display: "⌥Space")
}

public struct TriggerSettings: Codable, Hashable, Sendable {
    public var enabled: Set<TriggerKind>
    public var shortcut: KeyboardShortcut
    /// Force click opens the wheel only when text is selected, leaving Look Up alone otherwise.
    public var forceClickNeedsSelection: Bool

    public init(
        enabled: Set<TriggerKind>, shortcut: KeyboardShortcut = .optionSpace, forceClickNeedsSelection: Bool = false
    ) {
        self.enabled = enabled
        self.shortcut = shortcut
        self.forceClickNeedsSelection = forceClickNeedsSelection
    }

    public static let `default` = TriggerSettings(enabled: [.forceClick, .keyboardShortcut])
}

/// A trigger fired: open the wheel here (screen coordinates, AppKit origin bottom-left).
public struct TriggerEvent: Sendable, Equatable {
    public let kind: TriggerKind
    public let location: CGPoint

    public init(kind: TriggerKind, location: CGPoint) {
        self.kind = kind
        self.location = location
    }
}
