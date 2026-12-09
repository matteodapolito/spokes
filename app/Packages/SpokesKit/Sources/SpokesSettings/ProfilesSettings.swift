import AppKit
import SpokesCore
import SpokesDesignSystem
import SwiftUI
import UniformTypeIdentifiers

/// Per-app profiles: tone, language and (optionally) their own wheel.
struct ProfilesSettings: View {
    @Environment(ConfigurationStore.self) private var store
    @State private var selection: Profile.ID?
    @State private var isPickingApp = false

    private var profiles: [Profile] { store.configuration.profiles }

    var body: some View {
        HStack(spacing: 0) {
            List(selection: $selection) {
                ForEach(profiles) { profile in
                    Label(profile.name, systemImage: profile.isDefault ? "globe" : "app")
                        .tag(profile.id)
                }
            }
            .listStyle(.sidebar)
            .frame(width: 190)
            .safeAreaInset(edge: .bottom) {
                HStack {
                    Button("Add App…", systemImage: "plus") { addProfile() }
                        .buttonStyle(.borderless)
                    Spacer()
                }
                .padding(Spacing.xSmall)
            }

            Divider()

            if let index = profiles.firstIndex(where: { $0.id == selection }) {
                ProfileEditor(profile: profileBinding(index), canDelete: !profiles[index].isDefault) {
                    store.update { $0.profiles.remove(at: index) }
                    selection = store.configuration.defaultProfile.id
                }
            } else {
                ContentUnavailableView("Pick a profile", systemImage: "app.badge")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear { selection = selection ?? store.configuration.defaultProfile.id }
        .fileImporter(isPresented: $isPickingApp, allowedContentTypes: [.application]) { result in
            if case .success(let url) = result { createProfile(for: url) }
        }
    }

    private func profileBinding(_ index: Int) -> Binding<Profile> {
        Binding(
            get: { store.configuration.profiles[index] },
            set: { value in store.update { $0.profiles[index] = value } }
        )
    }

    private func addProfile() {
        isPickingApp = true
    }

    private func createProfile(for appURL: URL) {
        guard let bundle = Bundle(url: appURL), let identifier = bundle.bundleIdentifier else { return }
        let name = FileManager.default.displayName(atPath: appURL.path).replacingOccurrences(of: ".app", with: "")
        let base = store.configuration.defaultProfile
        let profile = Profile(
            name: name, bundleIdentifiers: [identifier], tone: base.tone, targetLanguage: base.targetLanguage)
        store.update { $0.profiles.append(profile) }
        selection = profile.id
    }
}

private struct ProfileEditor: View {
    @Environment(ConfigurationStore.self) private var store
    @Binding var profile: Profile
    let canDelete: Bool
    let onDelete: () -> Void

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $profile.name)
                TextField("Tone", text: $profile.tone, prompt: Text("e.g. friendly and direct"))
                TextField("Translate into", text: $profile.targetLanguage)
            } footer: {
                if profile.isDefault {
                    Text("Used in every app without its own profile.")
                } else {
                    Text("Used in \(profile.bundleIdentifiers.joined(separator: ", ")).")
                }
            }
            if !profile.isDefault {
                Section("Wheel") {
                    Toggle(
                        "Use its own spokes",
                        isOn: Binding(
                            get: { !profile.actionIDs.isEmpty },
                            set: { profile.actionIDs = $0 ? store.configuration.wheel : [] }
                        ))
                    if !profile.actionIDs.isEmpty {
                        ForEach(store.configuration.actions) { action in
                            Toggle(
                                isOn: Binding(
                                    get: { profile.actionIDs.contains(action.id) },
                                    set: { isOn in
                                        if isOn, profile.actionIDs.count < SpokesConfiguration.maxSpokes {
                                            profile.actionIDs.append(action.id)
                                        } else if !isOn, profile.actionIDs.count > 1 {
                                            profile.actionIDs.removeAll { $0 == action.id }
                                        }
                                    }
                                )
                            ) {
                                Label(action.name, systemImage: action.symbol)
                            }
                        }
                    }
                }
                Section {
                    Button("Delete Profile", role: .destructive, action: onDelete)
                }
            }
        }
        .formStyle(.grouped)
    }
}
