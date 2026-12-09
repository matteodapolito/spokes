import Foundation
import Testing

@testable import SpokesCore

@Suite struct ConfigurationTests {
    @Test func migrationAddsNewBuiltInsWithoutTouchingTheWheel() {
        var old = BuiltIns.configuration
        old.actions.removeAll { $0.id == BuiltIns.reply.id }
        old.wheel = [BuiltIns.polish.id]
        let migrated = ConfigurationStore.migrate(old)
        #expect(migrated.action(id: BuiltIns.reply.id) != nil)
        #expect(migrated.wheel == [BuiltIns.polish.id])
    }

    @Test func migrationRestoresTheDefaultProfile() {
        var old = BuiltIns.configuration
        old.profiles = []
        #expect(ConfigurationStore.migrate(old).defaultProfile.isDefault)
    }

    @Test func configurationRoundTripsThroughJSON() throws {
        let configuration = BuiltIns.configuration
        let data = try JSONEncoder().encode(configuration)
        #expect(try JSONDecoder().decode(SpokesConfiguration.self, from: data) == configuration)
    }

    @MainActor
    @Test func storeSavesAndReloads() throws {
        let url = FileManager.default.temporaryDirectory
            .appending(path: UUID().uuidString).appending(path: "configuration.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = ConfigurationStore(fileURL: url)
        store.update { $0.hasCompletedOnboarding = true }
        #expect(ConfigurationStore(fileURL: url).configuration.hasCompletedOnboarding)
    }

    @Test func documentsWithoutNewerFieldsStillLoad() throws {
        let json = """
            {"version": 1, "actions": [{"id": "5B0C0001-0000-4000-8000-000000000001", "name": "Polish",
              "symbol": "wand.and.sparkles", "isBuiltIn": true,
              "kind": {"aiText": {"_0": {"template": "x", "tier": "standard", "output": "replace", "parameters": {}}}}}],
             "profiles": [], "wheel": [], "triggers": {"enabled": ["forceClick"],
              "shortcut": {"keyCode": 49, "carbonModifiers": 2048, "display": "⌥Space"}, "forceClickNeedsSelection": false}}
            """
        let decoded = try JSONDecoder().decode(SpokesConfiguration.self, from: Data(json.utf8))
        #expect(decoded.actions.first?.tint == .graphite)
        #expect(decoded.actions.first?.detail == "")
        #expect(decoded.hapticsEnabled)
        #expect(!decoded.hasCompletedOnboarding)

        let migrated = ConfigurationStore.migrate(decoded)
        #expect(migrated.action(id: BuiltIns.polish.id)?.tint == BuiltIns.polish.tint)
        #expect(migrated.action(id: BuiltIns.polish.id)?.detail == BuiltIns.polish.detail)
        #expect(migrated.version == SpokesConfiguration.currentVersion)
    }

    @Test func migrationKeepsAUserEditedDescription() {
        var old = BuiltIns.configuration
        old.version = 1
        if let index = old.actions.firstIndex(where: { $0.id == BuiltIns.fixGrammar.id }) {
            old.actions[index].detail = "Mine"
        }
        #expect(ConfigurationStore.migrate(old).action(id: BuiltIns.fixGrammar.id)?.detail == "Mine")
    }
}
