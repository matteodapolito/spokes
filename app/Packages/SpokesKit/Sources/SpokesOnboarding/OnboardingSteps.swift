import SpokesCore
import SpokesDesignSystem
import SpokesIntelligence
import SpokesPermissions
import SwiftUI

struct WelcomeStep: View {
    @Environment(ConfigurationStore.self) private var store
    @State private var progress = 0.0

    var body: some View {
        VStack(spacing: Spacing.xLarge) {
            SpokesMark(progress: progress)
                .frame(width: 140, height: 140)
                .onAppear {
                    withAnimation(.spring(response: 0.9, dampingFraction: 0.7).delay(0.15)) { progress = 1 }
                }
            ScreenHeader(
                "Welcome to Spokes",
                subtitle:
                    "Select text, press, flick. The right words, in the right tone, without leaving the app you're in."
            )
            AppLanguagePicker { language in
                // Translate targets the user's language until they choose another one.
                store.update { configuration in
                    guard let index = configuration.profiles.firstIndex(where: \.isDefault),
                        AppLanguage.allCases.map(\.englishName).contains(configuration.profiles[index].targetLanguage)
                    else { return }
                    configuration.profiles[index].targetLanguage = language.englishName
                }
            }
        }
    }
}

struct GestureStep: View {
    @Environment(ConfigurationStore.self) private var store
    let isMultitouchAvailable: Bool

    private var options: [TriggerKind] {
        let trackpad: [TriggerKind] =
            isMultitouchAvailable
            ? [.forceClick, .threeFingerTap, .fourFingerTap, .threeFingerClick]
            : [.forceClick]
        return trackpad + [.optionClick]
    }

    private var selected: TriggerKind? {
        options.first { store.configuration.triggers.enabled.contains($0) }
    }

    var body: some View {
        VStack(spacing: Spacing.large) {
            ScreenHeader("How do you want to open the wheel?", subtitle: "You can change it any time in Settings.")
            ScrollView {
                VStack(spacing: Spacing.small) {
                    ForEach(options) { kind in
                        OptionCard(
                            symbol: kind.symbol,
                            title: kind.title,
                            detail: kind.detail,
                            isSelected: selected == kind
                        ) {
                            choose(kind)
                        }
                    }
                }
                .padding(2)
            }
            .scrollIndicators(.never)
            if let conflict = selected?.systemConflict {
                Label(conflict, systemImage: "info.circle")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: Spacing.xSmall) {
                Text("The keyboard shortcut always works too:")
                    .foregroundStyle(.secondary)
                KeyCap(store.configuration.triggers.shortcut.display)
            }
            .font(.callout)
        }
    }

    private func choose(_ kind: TriggerKind) {
        store.update { configuration in
            configuration.triggers.enabled = [kind, .keyboardShortcut]
        }
    }
}

struct PermissionStep: View {
    @Environment(PermissionsCenter.self) private var permissions
    /// Set after a while without the grant: the switch may belong to an older copy of Spokes.
    @State private var isTakingLong = false

    var body: some View {
        VStack(spacing: Spacing.xLarge) {
            Image(systemName: permissions.isAccessibilityGranted ? "checkmark.shield.fill" : "hand.raised.circle")
                .font(.system(size: 64, weight: .light))
                .foregroundStyle(permissions.isAccessibilityGranted ? .green : Brand.ember)
                .contentTransition(.symbolEffect(.replace))
            ScreenHeader(
                "Let Spokes see your gesture and your text",
                subtitle:
                    "Accessibility lets Spokes notice the gesture, read the text you select and paste the result. Spokes never reads anything you haven't selected."
            )
            StatusBadge(
                isDone: permissions.isAccessibilityGranted,
                doneLabel: "Accessibility is on",
                pendingLabel: "Waiting for Accessibility"
            )
            if !permissions.isAccessibilityGranted {
                VStack(spacing: Spacing.small) {
                    Button("Open System Settings") { permissions.requestAccessibility() }
                        .buttonStyle(.glassProminent)
                        .tint(Brand.ember)
                        .controlSize(.large)
                    Text("Turn on Spokes in Privacy & Security › Accessibility. This page moves on by itself.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    if isTakingLong {
                        Text(
                            "Spokes is already on but nothing happens? Select it in the list, remove it with −, then press Open System Settings again."
                        )
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .transition(.opacity)
                    }
                }
            }
        }
        .animation(.default, value: isTakingLong)
        .onAppear { permissions.startPolling() }
        .task {
            try? await Task.sleep(for: .seconds(12))
            isTakingLong = true
        }
    }
}

struct ToneStep: View {
    @Environment(ConfigurationStore.self) private var store
    private static let tones = [
        "clear, warm and direct",
        "friendly and casual",
        "concise and professional",
        "formal and polite",
    ]
    private static let languages = ["English", "Italian", "Spanish", "French", "German", "Portuguese", "Japanese"]

    private var profile: Profile { store.configuration.defaultProfile }

    var body: some View {
        VStack(spacing: Spacing.large) {
            ScreenHeader(
                "How do you like to sound?",
                subtitle: "Polish, Shorten and Reply use this tone. Later you can give each app its own."
            )
            Form {
                Picker("Tone", selection: binding(\.tone)) {
                    ForEach(Self.tones, id: \.self) { Text($0.capitalizedFirst).tag($0) }
                    if !Self.tones.contains(profile.tone) { Text(profile.tone).tag(profile.tone) }
                }
                TextField("Or describe it", text: binding(\.tone))
                Picker("Translate into", selection: binding(\.targetLanguage)) {
                    ForEach(Self.languages, id: \.self) { Text($0).tag($0) }
                }
            }
            .formStyle(.grouped)
            .scrollDisabled(true)
            .frame(maxWidth: 440, maxHeight: 220)
        }
    }

    private func binding(_ keyPath: WritableKeyPath<Profile, String>) -> Binding<String> {
        Binding(
            get: { profile[keyPath: keyPath] },
            set: { value in
                store.update { configuration in
                    guard let index = configuration.profiles.firstIndex(where: \.isDefault) else { return }
                    configuration.profiles[index][keyPath: keyPath] = value
                }
            }
        )
    }
}

struct AIStep: View {
    @Environment(AISetupStore.self) private var ai

    var body: some View {
        VStack(spacing: Spacing.medium) {
            ScreenHeader(
                "Connect your AI",
                subtitle:
                    "Spokes uses the AI account you already have. Your text goes straight from your Mac to it, never through us."
            )
            Form {
                AIConnectionForm()
            }
            .formStyle(.grouped)
            .frame(maxWidth: 500)
        }
    }
}

struct PracticeStep: View {
    @Environment(ConfigurationStore.self) private var store
    @State private var sample =
        "hey can u send me the deck before tmrw, i need to check few things before the meeting thx"

    var body: some View {
        VStack(spacing: Spacing.large) {
            ScreenHeader("Try it", subtitle: practiceHint)
            TextEditor(text: $sample)
                .font(.title3)
                .scrollContentBackground(.hidden)
                .padding(Spacing.medium)
                .frame(maxWidth: 460, maxHeight: 140)
                .glassEffect(.regular, in: .rect(cornerRadius: Radius.medium))
            Text("Then pick Polish. Spokes replaces the text right here.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private var practiceHint: LocalizedStringKey {
        let trackpad = store.configuration.triggers.enabled.first { $0 != .keyboardShortcut }
        switch trackpad {
        case .forceClick: return "Select the message below, then press firmly on the trackpad."
        case .threeFingerTap: return "Select the message below, then tap with three fingers."
        case .fourFingerTap: return "Select the message below, then tap with four fingers."
        case .threeFingerClick: return "Select the message below, then click with three fingers."
        case .optionClick: return "Select the message below, then hold ⌥ and click."
        case .keyboardShortcut, nil: return "Select the message below, then press your shortcut."
        }
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
