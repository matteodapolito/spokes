import Foundation
import SpokesCore
import Testing

@testable import SpokesIntelligence

final class MemorySecrets: SecretStoring, @unchecked Sendable {
    // Tests only touch it from the main actor; the lock-free storage is fine there.
    var values: [String: String] = [:]

    func string(for account: String) -> String? { values[account] }

    func set(_ value: String?, for account: String) throws { values[account] = value }
}

@MainActor
@Suite struct AISetupStoreTests {
    private func defaults() -> UserDefaults {
        let name = "AISetupStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func readyNeedsAKeyAndAModel() throws {
        let secrets = MemorySecrets()
        let store = AISetupStore(secrets: secrets, defaults: defaults())
        #expect(!store.isReady)
        store.model = "claude-x"
        #expect(!store.isReady)
        try secrets.set("sk-ant-0123456789", for: AIProvider.anthropic.keychainAccount)
        let reloaded = AISetupStore(secrets: secrets, defaults: defaults())
        reloaded.model = "claude-x"
        #expect(reloaded.isReady)
        #expect(reloaded.connection()?.apiKey == "sk-ant-0123456789")
    }

    @Test func localServerNeedsNoKey() {
        let store = AISetupStore(secrets: MemorySecrets(), defaults: defaults())
        store.provider = .custom
        store.customBaseURL = "http://localhost:11434/v1"
        store.model = "llama"
        #expect(store.isReady)
        #expect(store.connection()?.apiKey == nil)
        store.customBaseURL = "not a url"
        #expect(!store.isReady)
    }

    @Test func settingsSurviveRelaunch() {
        let defaults = defaults()
        let store = AISetupStore(secrets: MemorySecrets(), defaults: defaults)
        store.provider = .openRouter
        store.model = "a/b"
        let relaunched = AISetupStore(secrets: MemorySecrets(), defaults: defaults)
        #expect(relaunched.provider == .openRouter)
        #expect(relaunched.model == "a/b")
    }

    @Test func masksKeys() {
        #expect(SecretMask.mask("sk-ant-api03-abcdefghijkl") == "sk-ant…ijkl")
        #expect(SecretMask.mask("short") == "••••••••")
    }
}
