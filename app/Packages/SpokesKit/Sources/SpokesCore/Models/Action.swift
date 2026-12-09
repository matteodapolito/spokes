import Foundation

/// One spoke of the wheel.
public struct Action: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    /// An SF Symbol name.
    public var symbol: String
    public var kind: ActionKind
    /// The spoke's colour on the wheel.
    public var tint: ActionTint
    /// A few words under the name on the wheel, e.g. "Spelling and grammar".
    public var detail: String
    /// Shipped with the app; it can be edited and hidden but not deleted.
    public var isBuiltIn: Bool

    public init(
        id: UUID = UUID(),
        name: String,
        symbol: String,
        kind: ActionKind,
        tint: ActionTint = .graphite,
        detail: String = "",
        isBuiltIn: Bool = false
    ) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.kind = kind
        self.tint = tint
        self.detail = detail
        self.isBuiltIn = isBuiltIn
    }

    /// Whether the action needs selected text to run.
    public var requiresSelection: Bool {
        switch kind {
        case .aiText(let ai): ai.input == .selection
        case .openURL, .runShortcut, .insertSnippet, .runScript: false
        }
    }

    /// Whether running the action starts by listening, given whether text is selected.
    public func listens(hasSelection: Bool) -> Bool {
        guard case .aiText(let ai) = kind else { return false }
        switch ai.input {
        case .selection: return false
        case .voice: return true
        case .selectionOrVoice: return !hasSelection
        }
    }

    /// The setup questions this action asks, in order.
    public var setupQuestions: [SetupQuestion] {
        guard case .aiText(let ai) = kind else { return [] }
        var questions = ai.setup.filter { $0 != .speechLanguage }
        if ai.input != .selection { questions.append(.speechLanguage) }
        return questions
    }

    /// The questions not answered yet. Non-empty means the setup runs before the action does.
    public var pendingSetup: [SetupQuestion] {
        guard case .aiText(let ai) = kind else { return [] }
        return setupQuestions.filter { ai.parameters[$0.rawValue] == nil }
    }

    /// Save setup answers into the action.
    public mutating func applySetup(_ answers: [String: String]) {
        guard case .aiText(var ai) = kind else { return }
        ai.parameters.merge(answers) { _, new in new }
        kind = .aiText(ai)
    }

    public var usesAI: Bool {
        if case .aiText = kind { return true }
        return false
    }
}

extension Action {
    // Documents saved before `tint` and `detail` existed still load.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        symbol = try container.decode(String.self, forKey: .symbol)
        kind = try container.decode(ActionKind.self, forKey: .kind)
        tint = try container.decodeIfPresent(ActionTint.self, forKey: .tint) ?? .graphite
        detail = try container.decodeIfPresent(String.self, forKey: .detail) ?? ""
        isBuiltIn = try container.decode(Bool.self, forKey: .isBuiltIn)
    }
}

/// The colours a spoke can take. Named, not RGB: the design system maps each to a system
/// colour that adapts to light and dark mode.
public enum ActionTint: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case ember, amber, green, teal, blue, indigo, purple, pink, graphite

    public var id: String { rawValue }
}

public enum ActionKind: Codable, Hashable, Sendable {
    case aiText(AITextAction)
    /// `{{selection}}` in the URL is replaced with the percent-encoded selection.
    case openURL(String)
    /// The name of a shortcut in the Shortcuts app; the selection is its input.
    case runShortcut(String)
    case insertSnippet(String)
    case runScript(ScriptAction)
}

public struct AITextAction: Codable, Hashable, Sendable {
    /// The instruction, with `{{placeholders}}` filled from the active profile and `parameters`.
    public var template: String
    public var output: OutputMode
    /// Where the text comes from: the selection, the user's voice, or either.
    public var input: ActionInputSource
    /// The questions asked once before the first run; each answer adds a line to the instruction.
    public var setup: [SetupQuestion]
    /// Setup answers and per-action values that override the profile's, keyed by placeholder,
    /// e.g. `["tone": "direct and concise"]`.
    public var parameters: [String: String]

    public init(
        template: String,
        output: OutputMode = .replace,
        input: ActionInputSource = .selection,
        setup: [SetupQuestion] = [],
        parameters: [String: String] = [:]
    ) {
        self.template = template
        self.output = output
        self.input = input
        self.setup = setup
        self.parameters = parameters
    }

    // Actions saved before `input` and `setup` existed still load.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        template = try container.decode(String.self, forKey: .template)
        output = try container.decode(OutputMode.self, forKey: .output)
        input = try container.decodeIfPresent(ActionInputSource.self, forKey: .input) ?? .selection
        setup = try container.decodeIfPresent([SetupQuestion].self, forKey: .setup) ?? []
        parameters = try container.decodeIfPresent([String: String].self, forKey: .parameters) ?? [:]
    }
}

public struct ScriptAction: Codable, Hashable, Sendable {
    public enum Language: String, Codable, CaseIterable, Sendable {
        case shell
        case appleScript
    }

    public var language: Language
    public var source: String
    /// What to do with the script's standard output.
    public var output: OutputMode

    public init(language: Language, source: String, output: OutputMode = .copy) {
        self.language = language
        self.source = source
        self.output = output
    }
}

/// What happens to an action's text result.
public enum OutputMode: String, Codable, CaseIterable, Hashable, Sendable {
    /// Replace the selection in place.
    case replace
    /// Put the result on the clipboard.
    case copy
    /// Show the result (streamed) with Replace and Copy buttons.
    case preview
}
