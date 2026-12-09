import Foundation
import Observation
import SpokesCore

/// The user's AI connection: provider and model in preferences, keys in the
/// Keychain. Onboarding and Settings bind to it; the app asks it for the service to run.
@MainActor
@Observable
public final class AISetupStore {
    /// The state of the last check of the key and model list.
    public enum Check: Equatable {
        case idle
        case checking
        case connected
        case failed(String)
    }

    public private(set) var settings: AISettings
    /// The current provider's models, once loaded.
    public private(set) var models: [AIModel] = []
    public private(set) var check: Check = .idle
    /// Bumped when a key changes, so views re-read `hasKey` and `maskedKey`.
    public private(set) var keyRevision = 0

    private let secrets: any SecretStoring
    /// Keys read once per launch, so views don't hit the Keychain on every render.
    @ObservationIgnored private var keyCache: [AIProvider: String] = [:]
    @ObservationIgnored private var keyCacheMisses: Set<AIProvider> = []
    private let defaults: UserDefaults
    private let session: URLSession
    private static let settingsKey = "aiSettings"

    public init(
        secrets: any SecretStoring = Keychain(), defaults: UserDefaults = .standard, session: URLSession = .shared
    ) {
        self.secrets = secrets
        self.defaults = defaults
        self.session = session
        if let data = defaults.data(forKey: Self.settingsKey),
            let saved = try? JSONDecoder().decode(AISettings.self, from: data)
        {
            settings = saved
        } else {
            settings = AISettings()
        }
    }

    // MARK: - Choices

    public var provider: AIProvider {
        get { settings.provider }
        set {
            guard newValue != settings.provider else { return }
            settings.provider = newValue
            models = []
            check = .idle
            save()
        }
    }

    /// The model picked for the current provider.
    public var model: String? {
        get { settings.model(for: settings.provider) }
        set {
            settings.models[settings.provider.rawValue] = newValue
            save()
        }
    }

    public var customBaseURL: String {
        get { settings.customBaseURL }
        set {
            settings.customBaseURL = newValue
            models = []
            check = .idle
            save()
        }
    }

    // MARK: - Keys

    public func hasKey(for provider: AIProvider) -> Bool {
        _ = keyRevision
        return key(for: provider) != nil
    }

    public func maskedKey(for provider: AIProvider) -> String? {
        _ = keyRevision
        return key(for: provider).map(SecretMask.mask)
    }

    /// Saves the key for the current provider and checks it by loading the model list.
    public func saveKey(_ key: String) async throws {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        try secrets.set(trimmed.isEmpty ? nil : trimmed, for: settings.provider.keychainAccount)
        forgetCachedKey(for: settings.provider)
        keyRevision += 1
        Log.ai.notice("Saved a key for \(self.settings.provider.rawValue, privacy: .public)")
        await loadModels()
    }

    public func removeKey() throws {
        try secrets.set(nil, for: settings.provider.keychainAccount)
        forgetCachedKey(for: settings.provider)
        keyRevision += 1
        models = []
        check = .idle
        Log.ai.notice("Removed the key for \(self.settings.provider.rawValue, privacy: .public)")
    }

    private func key(for provider: AIProvider) -> String? {
        if let cached = keyCache[provider] { return cached }
        if keyCacheMisses.contains(provider) { return nil }
        guard let stored = secrets.string(for: provider.keychainAccount), !stored.isEmpty else {
            keyCacheMisses.insert(provider)
            return nil
        }
        keyCache[provider] = stored
        return stored
    }

    private func forgetCachedKey(for provider: AIProvider) {
        keyCache[provider] = nil
        keyCacheMisses.remove(provider)
    }

    // MARK: - Connection

    /// Whether AI actions can run: a key where one is needed, an API root and a model.
    public var isReady: Bool { connection() != nil }

    /// What's still missing before AI actions can run, for the current provider.
    public var canLoadModels: Bool {
        _ = keyRevision
        return settings.baseURL != nil && (!settings.provider.requiresKey || key(for: settings.provider) != nil)
    }

    public func connection() -> ProviderConnection? {
        _ = keyRevision
        let provider = settings.provider
        guard let baseURL = settings.baseURL, let model = settings.model(for: provider) else { return nil }
        let key = key(for: provider)
        if provider.requiresKey && key == nil { return nil }
        return ProviderConnection(provider: provider, baseURL: baseURL, apiKey: key, model: model)
    }

    /// The service for the next AI run.
    public func makeService() -> IntelligenceServing {
        connection()?.makeService(session: session) ?? UnavailableIntelligenceService()
    }

    /// Loads the provider's models, which also proves the key and the address work.
    public func loadModels() async {
        let provider = settings.provider
        guard let baseURL = settings.baseURL else {
            check = .failed(String(localized: "Enter the address of your AI server, like http://localhost:11434/v1."))
            return
        }
        let key = key(for: provider)
        guard key != nil || !provider.requiresKey else {
            check = .idle
            return
        }
        check = .checking
        let probe = ProviderConnection(provider: provider, baseURL: baseURL, apiKey: key, model: "")
        do {
            let loaded = try await ModelCatalog.models(for: probe, session: session)
            guard provider == settings.provider else { return }
            models = loaded
            check = .connected
            if let model, !loaded.contains(where: { $0.id == model }) {
                Log.ai.notice("The chosen model is no longer listed by \(provider.rawValue, privacy: .public)")
            }
        } catch {
            guard provider == settings.provider else { return }
            models = []
            check = .failed((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
        }
    }

    // MARK: - Storage

    private func save() {
        if let data = try? JSONEncoder().encode(settings) { defaults.set(data, forKey: Self.settingsKey) }
    }
}
