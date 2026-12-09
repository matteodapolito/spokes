import Foundation

/// A question an AI action asks once, before its first run (or when it joins the wheel).
/// Each answer is a choice from a short list, or free text after "Other". The answer is saved
/// in `AITextAction.parameters[rawValue]` and becomes one line of the instruction.
public enum SetupQuestion: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case tone
    case length
    case language
    case format
    case signoff
    /// The language the user speaks to a voice action. Asked automatically for voice input.
    case speechLanguage

    public var id: String { rawValue }

    /// The questions a user can choose to ask in the action editor (speechLanguage follows
    /// the input instead).
    public static let askable: [SetupQuestion] = [.tone, .length, .language, .format, .signoff]

    /// Short name, for settings.
    public var title: String {
        switch self {
        case .tone: String(localized: "Tone")
        case .length: String(localized: "Length")
        case .language: String(localized: "Language")
        case .format: String(localized: "Format")
        case .signoff: String(localized: "Sign-off")
        case .speechLanguage: String(localized: "Spoken language")
        }
    }

    /// The question as the setup flow asks it.
    public var prompt: String {
        switch self {
        case .tone: String(localized: "How should it sound?")
        case .length: String(localized: "How long should it be?")
        case .language: String(localized: "Which language should it be in?")
        case .format: String(localized: "What should your words become?")
        case .signoff: String(localized: "How do you sign off?")
        case .speechLanguage: String(localized: "Which language will you speak?")
        }
    }

    /// Whether "Other" lets the user type their own answer.
    public var allowsOther: Bool { self != .speechLanguage }

    /// The choices, the first one being the default.
    public var options: [SetupOption] {
        switch self {
        case .tone:
            [
                SetupOption(String(localized: "Match the app"), value: SetupOption.followProfile),
                SetupOption(String(localized: "Friendly"), value: "friendly and warm"),
                SetupOption(String(localized: "Professional"), value: "professional and polished"),
                SetupOption(String(localized: "Direct"), value: "direct and concise"),
            ]
        case .length:
            [
                SetupOption(String(localized: "Short"), value: "short, a few sentences"),
                SetupOption(String(localized: "Medium"), value: "medium"),
                SetupOption(String(localized: "Detailed"), value: "detailed and complete"),
            ]
        case .language:
            [SetupOption(String(localized: "Same as my text"), value: SetupOption.sameAsInput)]
                + ["en", "it", "es", "fr", "de"].map { code in
                    SetupOption(
                        Locale.current.localizedString(forLanguageCode: code)?.localizedCapitalized ?? code,
                        value: Locale(identifier: "en").localizedString(forLanguageCode: code) ?? code
                    )
                }
        case .format:
            [
                SetupOption(String(localized: "Clean text"), value: "clean, well punctuated text, as I said it"),
                SetupOption(String(localized: "Chat message"), value: "a short chat message"),
                SetupOption(String(localized: "Email"), value: "a complete email"),
                SetupOption(String(localized: "Bullet points"), value: "a bulleted list"),
            ]
        case .signoff:
            Self.signoffOptions(fullName: NSFullUserName())
        case .speechLanguage:
            Self.speechLanguageOptions(preferred: Locale.preferredLanguages)
        }
    }

    /// The instruction line for an answer, or nil when the answer adds nothing.
    /// `fallback` is the profile's value, used when the answer defers to the app.
    public func instructionLine(answer: String, fallback: String?) -> String? {
        let value = answer == SetupOption.followProfile ? (fallback ?? "") : answer
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        switch self {
        case .tone: return "Tone: \(trimmed)."
        case .length: return "Length: \(trimmed)."
        case .language:
            return trimmed == SetupOption.sameAsInput
                ? "Write it in the same language as the text." : "Write it in \(trimmed)."
        case .format: return "Shape it as \(trimmed)."
        case .signoff:
            if trimmed == SetupOption.noSignoff { return "Do not add a sign-off." }
            // Our choices describe the closing, so it comes out in the email's language; a
            // sign-off the user typed is used as written.
            return options.contains { $0.value == trimmed }
                ? "Close with \(trimmed), written in the same language as the email."
                : "End with this sign-off, on its own lines: \(trimmed)"
        case .speechLanguage: return nil
        }
    }

    static func signoffOptions(fullName: String) -> [SetupOption] {
        let first = fullName.split(separator: " ").first.map(String.init) ?? fullName
        var options: [SetupOption] = []
        if !first.isEmpty {
            options += [
                SetupOption(String(localized: "Best, \(first)"), value: "a warm short closing, then my name: \(first)"),
                SetupOption(String(localized: "Thanks, \(first)"), value: "a short thank-you, then my name: \(first)"),
            ]
            if fullName != first {
                options.append(
                    SetupOption(
                        String(localized: "Kind regards, \(fullName)"),
                        value: "a formal closing, then my full name: \(fullName)"
                    ))
            }
        }
        options.append(SetupOption(String(localized: "No sign-off"), value: SetupOption.noSignoff))
        return options
    }

    static func speechLanguageOptions(preferred: [String]) -> [SetupOption] {
        var seen = Set<String>()
        return (preferred + ["en-US"]).compactMap { identifier in
            let locale = Locale(identifier: identifier)
            guard let code = locale.language.languageCode?.identifier, seen.insert(code).inserted else { return nil }
            let label = Locale.current.localizedString(forIdentifier: identifier)?.localizedCapitalized ?? identifier
            return SetupOption(label, value: identifier)
        }
    }
}

/// One choice in a setup question.
public struct SetupOption: Hashable, Identifiable, Sendable {
    /// Defers to the app's profile (e.g. its tone).
    public static let followProfile = "@profile"
    public static let sameAsInput = "@same"
    public static let noSignoff = "@none"

    public let label: String
    /// What is saved, and what the instruction says.
    public let value: String

    public var id: String { value }

    public init(_ label: String, value: String) {
        self.label = label
        self.value = value
    }
}

/// Where an AI action's text comes from.
public enum ActionInputSource: String, Codable, CaseIterable, Hashable, Sendable {
    /// The selected text.
    case selection
    /// What the user says; the transcript is the text.
    case voice
    /// The selected text, or the user's voice when nothing is selected.
    case selectionOrVoice
}
