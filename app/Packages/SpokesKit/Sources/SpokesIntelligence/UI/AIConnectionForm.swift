import SpokesCore
import SpokesDesignSystem
import SwiftUI

/// Provider, key and model: the sections of a grouped `Form`, shared by onboarding and
/// Settings › AI (docs/privacy.md).
public struct AIConnectionForm: View {
    @Environment(AISetupStore.self) private var ai
    @State private var draftKey = ""
    @State private var isReplacingKey = false
    @State private var errorMessage: String?

    public init() {}

    public var body: some View {
        @Bindable var ai = ai
        Section {
            Picker("Provider", selection: $ai.provider) {
                ForEach(AIProvider.allCases) { provider in
                    Text(provider.displayName).tag(provider)
                }
            }
            if ai.provider == .custom {
                TextField(
                    "Address", text: $ai.customBaseURL, prompt: Text(verbatim: "http://localhost:11434/v1")
                )
                .onSubmit { Task { await ai.loadModels() } }
            }
        } footer: {
            if ai.provider == .custom {
                Text("Any server that speaks the OpenAI API, like Ollama or LM Studio on this Mac.")
            }
        }

        keySection
        modelSection
    }

    // MARK: - Key

    @ViewBuilder
    private var keySection: some View {
        let provider = ai.provider
        Section {
            if let masked = ai.maskedKey(for: provider), !isReplacingKey {
                LabeledContent("API key") {
                    Text(verbatim: masked).font(.body.monospaced()).foregroundStyle(.secondary)
                }
                HStack {
                    Button("Replace…") { isReplacingKey = true }
                    Button("Remove", role: .destructive) { removeKey() }
                    Spacer()
                    Button("Test") { Task { await ai.loadModels() } }
                        .disabled(ai.check == .checking)
                }
            } else {
                HStack {
                    SecureField(
                        provider.requiresKey ? LocalizedStringKey("API key") : "API key (optional)", text: $draftKey
                    )
                    .onSubmit(saveKey)
                    Button("Save", action: saveKey)
                        .disabled(draftKey.trimmingCharacters(in: .whitespaces).isEmpty)
                    if isReplacingKey {
                        Button("Cancel") {
                            isReplacingKey = false
                            draftKey = ""
                        }
                    }
                }
                if let url = provider.keyPageURL {
                    Link("Get a key from \(provider.displayName)", destination: url)
                }
            }
            if let errorMessage {
                Text(errorMessage).foregroundStyle(.red)
            }
        } header: {
            Text("API key")
        } footer: {
            Text(
                "Stored in this Mac's Keychain, never synced and never sent anywhere but \(provider.displayName). Tip: create a key just for Spokes, with a monthly spending limit."
            )
        }
    }

    private func saveKey() {
        let key = draftKey
        guard !key.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        errorMessage = nil
        Task {
            do {
                try await ai.saveKey(key)
                draftKey = ""
                isReplacingKey = false
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func removeKey() {
        errorMessage = nil
        do {
            try ai.removeKey()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Model

    @ViewBuilder
    private var modelSection: some View {
        Section {
            switch ai.check {
            case .checking:
                HStack(spacing: Spacing.xSmall) {
                    ProgressView().controlSize(.small)
                    Text("Connecting to \(ai.provider.displayName)…").foregroundStyle(.secondary)
                }
            case .failed(let message):
                Label(message, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                Button("Try again") { Task { await ai.loadModels() } }
            case .connected, .idle:
                EmptyView()
            }
            if ai.models.isEmpty {
                if let model = ai.model {
                    LabeledContent("Model", value: model)
                }
                if ai.check == .idle && ai.canLoadModels {
                    Button("Load models") { Task { await ai.loadModels() } }
                }
            } else {
                Picker("Model", selection: modelBinding) {
                    if ai.model == nil { Text("Choose a model").tag(String?.none) }
                    ForEach(ai.models) { model in
                        Text(model.name).tag(String?.some(model.id))
                    }
                    if let model = ai.model, !ai.models.contains(where: { $0.id == model }) {
                        Text(model).tag(String?.some(model))
                    }
                }
            }
        } header: {
            Text("Model")
        } footer: {
            if ai.check == .connected {
                Label(
                    ai.isReady ? "Connected. AI actions are ready." : "Connected. Choose the model Spokes should use.",
                    systemImage: "checkmark.circle.fill"
                )
                .foregroundStyle(.green)
            } else if !ai.canLoadModels {
                Text("Add your key to see the models you can use.")
            }
        }
        .task(id: ai.provider) {
            if ai.models.isEmpty, ai.canLoadModels, ai.check == .idle { await ai.loadModels() }
        }
    }

    private var modelBinding: Binding<String?> {
        Binding(get: { ai.model }, set: { ai.model = $0 })
    }
}
