import ServiceManagement
import SpokesCore
import SpokesDesignSystem
import SpokesPermissions
import SwiftUI

struct GeneralSettings: View {
    @Environment(ConfigurationStore.self) private var store
    @Environment(PermissionsCenter.self) private var permissions
    let isMultitouchAvailable: Bool
    let updates: AppUpdating
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    private var availableTriggers: [TriggerKind] {
        TriggerKind.allCases.filter { isMultitouchAvailable || !$0.usesMultitouch }
    }

    var body: some View {
        Form {
            Section {
                AppLanguagePicker()
            } header: {
                Text("Language")
            } footer: {
                Text("The language of Spokes itself. What it writes follows each app's profile.")
            }

            Section("Open the wheel with") {
                ForEach(availableTriggers) { kind in
                    Toggle(isOn: triggerBinding(kind)) {
                        Label {
                            VStack(alignment: .leading) {
                                Text(kind.title)
                                Text(kind.detail).font(.caption).foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: kind.symbol)
                        }
                    }
                }
                if store.configuration.triggers.enabled.contains(.keyboardShortcut) {
                    LabeledContent("Shortcut") { KeyCap(store.configuration.triggers.shortcut.display) }
                }
                if store.configuration.triggers.enabled.contains(.forceClick) {
                    Toggle(
                        "Force click opens the wheel only when text is selected",
                        isOn: configurationBinding(store, \.triggers.forceClickNeedsSelection)
                    )
                }
                Button("Trackpad Settings…") { permissions.openTrackpadSettings() }
            }

            Section("Permissions") {
                LabeledContent("Accessibility") {
                    StatusBadge(isDone: permissions.isAccessibilityGranted, doneLabel: "On", pendingLabel: "Off")
                }
                if !permissions.isAccessibilityGranted {
                    Button("Turn On…") { permissions.requestAccessibility() }
                }
            }

            Section {
                Toggle(isOn: configurationBinding(store, \.hapticsEnabled)) {
                    Text("Tap feedback on the trackpad")
                    Text("A light tap each time you move to another spoke.")
                }
            }

            Section {
                Toggle("Open Spokes at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in setLaunchAtLogin(enabled) }
            }

            UpdateSettings(updates: updates)
        }
        .formStyle(.grouped)
    }

    private func triggerBinding(_ kind: TriggerKind) -> Binding<Bool> {
        Binding(
            get: { store.configuration.triggers.enabled.contains(kind) },
            set: { isOn in
                store.update { configuration in
                    if isOn {
                        configuration.triggers.enabled.insert(kind)
                    } else if configuration.triggers.enabled.count > 1 {
                        configuration.triggers.enabled.remove(kind)
                    }
                }
            }
        )
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            Log.app.error("Launch at login failed: \(error.localizedDescription, privacy: .public)")
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}
