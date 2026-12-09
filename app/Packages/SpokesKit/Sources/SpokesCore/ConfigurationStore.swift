import Foundation
import Observation

/// Loads and saves `SpokesConfiguration` in Application Support. The single source of truth
/// for actions, profiles, the wheel and triggers; views bind to it, services read from it.
@MainActor
@Observable
public final class ConfigurationStore {
    public private(set) var configuration: SpokesConfiguration
    private let fileURL: URL

    public init(fileURL: URL = ConfigurationStore.defaultFileURL) {
        self.fileURL = fileURL
        self.configuration = Self.load(from: fileURL)
    }

    public static var defaultFileURL: URL {
        URL.applicationSupportDirectory
            .appending(path: "Spokes", directoryHint: .isDirectory)
            .appending(path: "configuration.json")
    }

    /// Change the configuration and save it.
    public func update(_ change: (inout SpokesConfiguration) -> Void) {
        var copy = configuration
        change(&copy)
        guard copy != configuration else { return }
        configuration = copy
        save()
    }

    public func reset() {
        configuration = BuiltIns.configuration
        save()
    }

    // MARK: - Persistence

    private static func load(from url: URL) -> SpokesConfiguration {
        guard let data = try? Data(contentsOf: url) else { return BuiltIns.configuration }
        do {
            let decoded = try JSONDecoder().decode(SpokesConfiguration.self, from: data)
            return migrate(decoded)
        } catch {
            Log.configuration.error("Configuration unreadable, keeping a backup and starting fresh: \(error)")
            try? FileManager.default.moveItem(at: url, to: url.appendingPathExtension("broken"))
            return BuiltIns.configuration
        }
    }

    /// Bring older documents up to `currentVersion`. Add a step per schema change.
    nonisolated static func migrate(_ configuration: SpokesConfiguration) -> SpokesConfiguration {
        var migrated = configuration
        // New built-in actions shipped in an update join the user's list (not their wheel).
        let known = Set(migrated.actions.map(\.id))
        migrated.actions += BuiltIns.all.filter { !known.contains($0.id) }
        // v2: built-ins gained a colour and a description.
        if configuration.version < 2 {
            for index in migrated.actions.indices where migrated.actions[index].isBuiltIn {
                guard let shipped = BuiltIns.all.first(where: { $0.id == migrated.actions[index].id }) else { continue }
                migrated.actions[index].tint = shipped.tint
                if migrated.actions[index].detail.isEmpty { migrated.actions[index].detail = shipped.detail }
            }
        }
        // Built-ins still on an instruction we shipped earlier get the current one.
        for index in migrated.actions.indices where migrated.actions[index].isBuiltIn {
            let id = migrated.actions[index].id
            guard case .aiText(var ai) = migrated.actions[index].kind,
                case .aiText(let shipped) = BuiltIns.all.first(where: { $0.id == id })?.kind,
                BuiltIns.previousTemplates[id]?.contains(ai.template) == true
            else { continue }
            ai.template = shipped.template
            migrated.actions[index].kind = .aiText(ai)
        }
        // v3: chosen sign-offs describe the closing instead of spelling it in English.
        if configuration.version < 3 {
            for index in migrated.actions.indices {
                guard case .aiText(var ai) = migrated.actions[index].kind, let old = ai.parameters["signoff"],
                    let new = migratedSignoff(old)
                else { continue }
                ai.parameters["signoff"] = new
                migrated.actions[index].kind = .aiText(ai)
            }
        }
        // Names and descriptions the user never changed follow the app's language.
        for index in migrated.actions.indices where migrated.actions[index].isBuiltIn {
            guard let keys = BuiltIns.localizationKeys[migrated.actions[index].id] else { continue }
            if let name = BuiltIns.relocalized(migrated.actions[index].name, key: keys.name) {
                migrated.actions[index].name = name
            }
            if let detail = BuiltIns.relocalized(migrated.actions[index].detail, key: keys.detail) {
                migrated.actions[index].detail = detail
            }
        }
        for index in migrated.profiles.indices {
            guard let key = BuiltIns.localizationKeys[migrated.profiles[index].id]?.name,
                let name = BuiltIns.relocalized(migrated.profiles[index].name, key: key)
            else { continue }
            migrated.profiles[index].name = name
        }
        if !migrated.profiles.contains(where: \.isDefault) {
            migrated.profiles.insert(BuiltIns.defaultProfile, at: 0)
        }
        migrated.version = SpokesConfiguration.currentVersion
        return migrated
    }

    /// "Thanks,\nAda" (what v2 saved for a chosen sign-off) → the matching description.
    nonisolated static func migratedSignoff(_ value: String) -> String? {
        let parts = value.split(separator: "\n", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { return nil }
        let name = parts[1]
        switch parts[0] {
        case "Best,": return "a warm short closing, then my name: \(name)"
        case "Thanks,": return "a short thank-you, then my name: \(name)"
        case "Kind regards,": return "a formal closing, then my full name: \(name)"
        default: return nil
        }
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(configuration).write(to: fileURL, options: .atomic)
        } catch {
            Log.configuration.error("Could not save the configuration: \(error)")
        }
    }
}
