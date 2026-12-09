import Foundation

/// Where AI actions run: the user's own account at one of these
/// providers, called straight from the Mac.
public enum AIProvider: String, Codable, CaseIterable, Identifiable, Sendable {
    case anthropic
    case openAI = "openai"
    case gemini
    case openRouter = "openrouter"
    /// Any OpenAI-compatible endpoint, e.g. Ollama or LM Studio on this Mac.
    case custom

    public var id: String { rawValue }

    /// The provider's name, as shown in the app and in errors.
    public var displayName: String {
        switch self {
        case .anthropic: "Anthropic"
        case .openAI: "OpenAI"
        case .gemini: "Google Gemini"
        case .openRouter: "OpenRouter"
        case .custom: String(localized: "Your AI server")
        }
    }

    public enum WireFormat: Sendable {
        /// The Anthropic Messages API.
        case anthropic
        /// The OpenAI Chat Completions API, which the other providers also speak.
        case openAICompatible
    }

    public var wireFormat: WireFormat {
        self == .anthropic ? .anthropic : .openAICompatible
    }

    /// The API root; nil for `custom`, where the user enters it.
    public var defaultBaseURL: URL? {
        switch self {
        case .anthropic: URL(string: "https://api.anthropic.com/v1")
        case .openAI: URL(string: "https://api.openai.com/v1")
        case .gemini: URL(string: "https://generativelanguage.googleapis.com/v1beta/openai")
        case .openRouter: URL(string: "https://openrouter.ai/api/v1")
        case .custom: nil
        }
    }

    /// The provider's page for creating a key.
    public var keyPageURL: URL? {
        switch self {
        case .anthropic: URL(string: "https://console.anthropic.com/settings/keys")
        case .openAI: URL(string: "https://platform.openai.com/api-keys")
        case .gemini: URL(string: "https://aistudio.google.com/apikey")
        case .openRouter: URL(string: "https://openrouter.ai/settings/keys")
        case .custom: nil
        }
    }

    /// Local servers usually need no key.
    public var requiresKey: Bool { self != .custom }

    /// The Keychain account that holds this provider's key.
    public var keychainAccount: String { "ai-key.\(rawValue)" }
}

/// The user's AI choices. Keys are not here: they live in the Keychain.
public struct AISettings: Codable, Equatable, Sendable {
    public var provider: AIProvider
    /// The model picked for each provider, by provider raw value. Always the user's choice.
    public var models: [String: String]
    /// The API root for `custom`, e.g. "http://localhost:11434/v1".
    public var customBaseURL: String

    public init(provider: AIProvider = .anthropic, models: [String: String] = [:], customBaseURL: String = "") {
        self.provider = provider
        self.models = models
        self.customBaseURL = customBaseURL
    }

    public func model(for provider: AIProvider) -> String? {
        models[provider.rawValue].flatMap { $0.isEmpty ? nil : $0 }
    }

    public var baseURL: URL? {
        if let url = provider.defaultBaseURL { return url }
        let trimmed = customBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), let scheme = url.scheme, ["http", "https"].contains(scheme),
            url.host() != nil
        else { return nil }
        return url
    }
}

/// A model a provider offers, as its `/models` endpoint lists it.
public struct AIModel: Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String

    public init(id: String, name: String? = nil) {
        self.id = id
        self.name = name ?? id
    }
}
