import SpokesCore
import SwiftUI

/// How triggers are presented in onboarding and Settings.
extension TriggerKind {
    public var title: LocalizedStringKey {
        switch self {
        case .forceClick: "Force click"
        case .threeFingerTap: "Three-finger tap"
        case .fourFingerTap: "Four-finger tap"
        case .threeFingerClick: "Three-finger click"
        case .keyboardShortcut: "Keyboard shortcut"
        case .optionClick: "Option-click"
        }
    }

    public var detail: LocalizedStringKey {
        switch self {
        case .forceClick: "Press firmly on the trackpad, then let go."
        case .threeFingerTap: "Tap the trackpad lightly with three fingers."
        case .fourFingerTap: "Tap the trackpad lightly with four fingers."
        case .threeFingerClick: "Click while three fingers rest on the trackpad."
        case .keyboardShortcut: "Press a shortcut, anywhere."
        case .optionClick: "Hold ⌥ and click. Works with any mouse."
        }
    }

    public var symbol: String {
        switch self {
        case .forceClick: "hand.point.up.left.and.text"
        case .threeFingerTap: "hand.tap"
        case .fourFingerTap: "hand.raised.fingers.spread"
        case .threeFingerClick: "hand.point.up"
        case .keyboardShortcut: "command"
        case .optionClick: "option"
        }
    }

    /// A gesture macOS may already use; onboarding explains how to free it.
    public var systemConflict: LocalizedStringKey? {
        switch self {
        case .forceClick:
            "macOS uses force click for Look Up. Spokes takes it over; you can still look up words with ⌃⌘D."
        case .threeFingerTap:
            "If Look Up uses three-finger tap, turn it off in Trackpad settings."
        case .threeFingerClick:
            "Turn off three-finger drag in Accessibility settings if you use it."
        case .fourFingerTap, .keyboardShortcut, .optionClick:
            nil
        }
    }
}
