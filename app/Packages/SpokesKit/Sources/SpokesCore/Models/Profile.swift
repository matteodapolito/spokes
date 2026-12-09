import Foundation

/// How Spokes writes in a group of apps: the tone, the languages, and which spokes appear.
public struct Profile: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    /// Bundle identifiers this profile applies to. Empty for the default profile.
    public var bundleIdentifiers: [String]
    /// Free text the AI follows, e.g. "friendly and direct, no corporate words".
    public var tone: String
    /// The language Translate targets, e.g. "English".
    public var targetLanguage: String
    /// The spokes, in order. Empty means the default wheel.
    public var actionIDs: [UUID]

    public init(
        id: UUID = UUID(),
        name: String,
        bundleIdentifiers: [String] = [],
        tone: String,
        targetLanguage: String,
        actionIDs: [UUID] = []
    ) {
        self.id = id
        self.name = name
        self.bundleIdentifiers = bundleIdentifiers
        self.tone = tone
        self.targetLanguage = targetLanguage
        self.actionIDs = actionIDs
    }

    public var isDefault: Bool { bundleIdentifiers.isEmpty }

    /// The values `{{placeholders}}` in action templates resolve to.
    public var templateValues: [String: String] {
        ["tone": tone, "language": targetLanguage]
    }
}
