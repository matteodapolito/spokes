import Foundation

/// Everything the user configures, saved as one human-readable JSON document.
public struct SpokesConfiguration: Codable, Hashable, Sendable {
    /// Bumped when the schema changes; `ConfigurationStore` migrates older documents.
    public static let currentVersion = 3
    /// The wheel shows at most this many spokes.
    public static let maxSpokes = 8

    public var version: Int
    public var actions: [Action]
    public var profiles: [Profile]
    /// The default wheel, in order (profiles may override it).
    public var wheel: [UUID]
    public var triggers: TriggerSettings
    public var hasCompletedOnboarding: Bool
    /// A trackpad tap each time the highlight moves to another spoke.
    public var hapticsEnabled: Bool

    public init(
        version: Int = SpokesConfiguration.currentVersion,
        actions: [Action],
        profiles: [Profile],
        wheel: [UUID],
        triggers: TriggerSettings,
        hasCompletedOnboarding: Bool = false,
        hapticsEnabled: Bool = true
    ) {
        self.version = version
        self.actions = actions
        self.profiles = profiles
        self.wheel = wheel
        self.triggers = triggers
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.hapticsEnabled = hapticsEnabled
    }

    public var defaultProfile: Profile {
        profiles.first(where: \.isDefault) ?? BuiltIns.defaultProfile
    }

    public func action(id: UUID) -> Action? {
        actions.first { $0.id == id }
    }
}

extension SpokesConfiguration {
    // Older documents lack the newer fields; they get their defaults.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decode(Int.self, forKey: .version)
        actions = try container.decode([Action].self, forKey: .actions)
        profiles = try container.decode([Profile].self, forKey: .profiles)
        wheel = try container.decode([UUID].self, forKey: .wheel)
        triggers = try container.decode(TriggerSettings.self, forKey: .triggers)
        hasCompletedOnboarding = try container.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboarding) ?? false
        hapticsEnabled = try container.decodeIfPresent(Bool.self, forKey: .hapticsEnabled) ?? true
    }
}

/// The actions and profile Spokes ships with. Ids are fixed so updates can find them.
public enum BuiltIns {
    public static let polish = Action(
        id: UUID(uuidString: "5B0C0001-0000-4000-8000-000000000001")!,
        name: String(localized: "Polish"),
        symbol: "wand.and.sparkles",
        kind: .aiText(
            AITextAction(
                template: """
                    Rewrite this so it reads clearly and naturally, keeping my meaning. Tidy the layout \
                    too: short paragraphs, line breaks where they help, a list only if the content is one. \
                    Tone: {{tone}}.
                    """
            )),
        tint: .ember,
        detail: String(localized: "Clearer, same meaning"),
        isBuiltIn: true
    )

    public static let translate = Action(
        id: UUID(uuidString: "5B0C0001-0000-4000-8000-000000000002")!,
        name: String(localized: "Translate"),
        symbol: "character.bubble",
        kind: .aiText(
            AITextAction(
                template: """
                    Translate this into {{language}} so it reads as if a native speaker wrote it. Keep \
                    its layout, and tidy it where it is messy. Tone: {{tone}}.
                    """
            )),
        tint: .blue,
        detail: String(localized: "Into your language"),
        isBuiltIn: true
    )

    public static let fixGrammar = Action(
        id: UUID(uuidString: "5B0C0001-0000-4000-8000-000000000003")!,
        name: String(localized: "Fix"),
        symbol: "checkmark.seal",
        kind: .aiText(
            AITextAction(
                template: "Fix spelling, grammar and punctuation only. Change nothing else."
            )),
        tint: .green,
        detail: String(localized: "Spelling and grammar"),
        isBuiltIn: true
    )

    public static let shorten = Action(
        id: UUID(uuidString: "5B0C0001-0000-4000-8000-000000000004")!,
        name: String(localized: "Shorten"),
        symbol: "arrow.down.right.and.arrow.up.left",
        kind: .aiText(
            AITextAction(template: "Make this about half as long without losing anything important. Tone: {{tone}}.")),
        tint: .purple,
        detail: String(localized: "About half as long"),
        isBuiltIn: true
    )

    public static let reply = Action(
        id: UUID(uuidString: "5B0C0001-0000-4000-8000-000000000005")!,
        name: String(localized: "Reply"),
        symbol: "arrowshape.turn.up.left",
        kind: .aiText(
            AITextAction(
                template: "This is a message I received. Write my reply to it. Tone: {{tone}}.",
                output: .preview
            )),
        tint: .teal,
        detail: String(localized: "Draft my answer"),
        isBuiltIn: true
    )

    public static let email = Action(
        id: UUID(uuidString: "5B0C0001-0000-4000-8000-000000000006")!,
        name: String(localized: "Email"),
        symbol: "envelope",
        kind: .aiText(
            AITextAction(
                template: """
                    Turn my notes into the body of an email, ready to paste into the message: a greeting, \
                    then the message in short paragraphs. Never write a subject line. Keep every fact from \
                    my notes and add none.
                    """,
                input: .selectionOrVoice,
                setup: [.tone, .length, .signoff]
            )),
        tint: .indigo,
        detail: String(localized: "Notes into an email"),
        isBuiltIn: true
    )

    public static let dictate = Action(
        id: UUID(uuidString: "5B0C0001-0000-4000-8000-000000000007")!,
        name: String(localized: "Dictate"),
        symbol: "mic",
        kind: .aiText(
            AITextAction(
                template: """
                    This is a transcript of what I said out loud. Remove filler words, false starts and \
                    repetitions, fix the punctuation, break it into paragraphs where I change subject, and \
                    keep my meaning and, where possible, my words.
                    """,
                input: .voice,
                setup: [.format, .tone]
            )),
        tint: .pink,
        detail: String(localized: "Speak, get clean text"),
        isBuiltIn: true
    )

    public static let all = [polish, translate, fixGrammar, shorten, reply, email, dictate]

    /// The catalog keys of each built-in's name and description, so they can follow the app's
    /// language after it changes.
    static let localizationKeys: [UUID: (name: String, detail: String)] = [
        polish.id: ("Polish", "Clearer, same meaning"),
        translate.id: ("Translate", "Into your language"),
        fixGrammar.id: ("Fix", "Spelling and grammar"),
        shorten.id: ("Shorten", "About half as long"),
        reply.id: ("Reply", "Draft my answer"),
        email.id: ("Email", "Notes into an email"),
        dictate.id: ("Dictate", "Speak, get clean text"),
        defaultProfile.id: ("Everywhere", ""),
    ]

    /// `key` in every language the app ships, plus the key itself.
    static func translations(of key: String, in bundle: Bundle = .main) -> Set<String> {
        var names: Set<String> = [key]
        for language in bundle.localizations {
            guard let path = bundle.path(forResource: language, ofType: "lproj"), let lproj = Bundle(path: path)
            else { continue }
            names.insert(lproj.localizedString(forKey: key, value: key, table: nil))
        }
        return names
    }

    /// `current` in today's language, if it is still `key` in some language (never renamed).
    static func relocalized(_ current: String, key: String) -> String? {
        guard !key.isEmpty, translations(of: key).contains(current) else { return nil }
        let localized = Bundle.main.localizedString(forKey: key, value: key, table: nil)
        return localized == current ? nil : localized
    }

    /// Instructions earlier versions shipped. A built-in still using one gets the current
    /// instruction on update; one the user rewrote is left alone.
    static let previousTemplates: [UUID: Set<String>] = [
        polish.id: ["Rewrite this so it reads clearly and naturally, keeping my meaning. Tone: {{tone}}."],
        translate.id: ["Translate this into {{language}}. Tone: {{tone}}."],
        email.id: [
            "Turn my notes into a complete email, ready to send, with a greeting. Keep every fact from my notes "
                + "and add none. If my notes name a subject, put it first as \"Subject: …\"."
        ],
        dictate.id: [
            "This is a transcript of what I said out loud. Remove filler words, false starts and repetitions, "
                + "fix the punctuation, and keep my meaning and, where possible, my words."
        ],
    ]

    public static let defaultProfile = Profile(
        id: UUID(uuidString: "5B0C0002-0000-4000-8000-000000000001")!,
        name: String(localized: "Everywhere"),
        tone: "clear, warm and direct",
        targetLanguage: "English"
    )

    public static var configuration: SpokesConfiguration {
        SpokesConfiguration(
            actions: all,
            profiles: [defaultProfile],
            wheel: all.map(\.id),
            triggers: .default
        )
    }
}
