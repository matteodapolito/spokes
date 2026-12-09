import SpokesCore
import SpokesDesignSystem
import SpokesIntelligence
import SwiftUI

/// Settings › AI: where AI actions run, the key, the model, and every host Spokes talks to.
struct AISettingsPane: View {
    @Environment(AISetupStore.self) private var ai

    var body: some View {
        Form {
            Section {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Your own API key").font(.headline)
                        Text("Your text goes straight from this Mac to the provider you choose.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Brand.ember)
                }
            } header: {
                Text("Where AI runs")
            }

            AIConnectionForm()

            Section {
                hostRow(
                    ai.settings.baseURL?.host() ?? ai.provider.displayName,
                    "When you run an AI action, test the key or load models.")
            } header: {
                Text("Privacy")
            } footer: {
                Text(
                    "These are the only places Spokes connects to. Spokes never stores or logs your text. Dictation is transcribed on this Mac: your voice never leaves it."
                )
            }
        }
        .formStyle(.grouped)
    }

    private func hostRow(_ host: String, _ detail: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: host).font(.body.monospaced())
            Text(detail).font(.caption).foregroundStyle(.secondary)
        }
    }
}
