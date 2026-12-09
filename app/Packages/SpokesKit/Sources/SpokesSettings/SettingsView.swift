import SpokesCore
import SpokesDesignSystem
import SpokesPermissions
import SwiftUI

/// The Settings window: General, Actions, Profiles, AI.
public struct SettingsView: View {
    /// The tabs, by id. The app opens a given one with `SettingsView.select(_:)`.
    public enum Pane: String {
        case general, actions, profiles, ai
    }

    private let isMultitouchAvailable: Bool
    private let updates: AppUpdating
    @AppStorage(SettingsView.paneKey) private var pane = Pane.general.rawValue
    private static let paneKey = "settingsPane"

    public init(isMultitouchAvailable: Bool, updates: AppUpdating) {
        self.isMultitouchAvailable = isMultitouchAvailable
        self.updates = updates
    }

    /// Opens the Settings window on `pane` next time it is shown.
    public static func select(_ pane: Pane) {
        UserDefaults.standard.set(pane.rawValue, forKey: paneKey)
    }

    public var body: some View {
        TabView(selection: $pane) {
            Tab("General", systemImage: "gearshape", value: Pane.general.rawValue) {
                GeneralSettings(isMultitouchAvailable: isMultitouchAvailable, updates: updates)
            }
            Tab("Actions", systemImage: "circle.grid.cross", value: Pane.actions.rawValue) {
                ActionsSettings()
            }
            Tab("Profiles", systemImage: "app.badge", value: Pane.profiles.rawValue) {
                ProfilesSettings()
            }
            Tab("AI", systemImage: "sparkles", value: Pane.ai.rawValue) {
                AISettingsPane()
            }
        }
        .frame(width: 620, height: 520)
    }
}

/// Binds a value inside the configuration, saving on every change.
@MainActor
func configurationBinding<Value>(
    _ store: ConfigurationStore,
    _ keyPath: WritableKeyPath<SpokesConfiguration, Value>
) -> Binding<Value> {
    Binding(
        get: { store.configuration[keyPath: keyPath] },
        set: { value in store.update { $0[keyPath: keyPath] = value } }
    )
}
