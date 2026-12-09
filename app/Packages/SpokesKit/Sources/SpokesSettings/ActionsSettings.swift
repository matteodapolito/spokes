import SpokesCore
import SpokesDesignSystem
import SwiftUI

/// The wheel (order, which spokes) and the action library.
struct ActionsSettings: View {
    @Environment(ConfigurationStore.self) private var store
    @State private var editing: Action?
    /// An action joining the wheel that first asks its setup questions.
    @State private var settingUp: Action?

    private var configuration: SpokesConfiguration { store.configuration }

    var body: some View {
        Form {
            Section {
                List {
                    ForEach(configuration.wheel, id: \.self) { id in
                        if let action = configuration.action(id: id) {
                            ActionRow(action: action, isOnWheel: true) {
                                toggleWheel(action)
                            } onEdit: {
                                editing = action
                            }
                        }
                    }
                    .onMove { from, to in store.update { $0.wheel.move(fromOffsets: from, toOffset: to) } }
                }
            } header: {
                Text("On the wheel")
            } footer: {
                Text(
                    "Drag to reorder. Up to \(SpokesConfiguration.maxSpokes) spokes; numbers 1–\(SpokesConfiguration.maxSpokes) pick them."
                )
            }

            Section("Library") {
                ForEach(configuration.actions.filter { !configuration.wheel.contains($0.id) }) { action in
                    ActionRow(action: action, isOnWheel: false) {
                        toggleWheel(action)
                    } onEdit: {
                        editing = action
                    }
                }
                Button("New Action…", systemImage: "plus") { createAction() }
            }
        }
        .formStyle(.grouped)
        .sheet(item: $editing) { action in
            ActionEditor(action: action) { saved in
                store.update { configuration in
                    if let index = configuration.actions.firstIndex(where: { $0.id == saved.id }) {
                        configuration.actions[index] = saved
                    } else {
                        configuration.actions.append(saved)
                    }
                }
            } onDelete: {
                store.update { configuration in
                    configuration.actions.removeAll { $0.id == action.id }
                    configuration.wheel.removeAll { $0 == action.id }
                }
            }
        }
        .sheet(item: $settingUp) { action in
            ActionSetupSheet(action: action) { answers in
                store.update { configuration in
                    if let index = configuration.actions.firstIndex(where: { $0.id == action.id }) {
                        configuration.actions[index].applySetup(answers)
                    }
                    if !configuration.wheel.contains(action.id),
                        configuration.wheel.count < SpokesConfiguration.maxSpokes
                    {
                        configuration.wheel.append(action.id)
                    }
                }
            }
        }
    }

    private func toggleWheel(_ action: Action) {
        let isAdding = !configuration.wheel.contains(action.id)
        if isAdding, !action.pendingSetup.isEmpty, configuration.wheel.count < SpokesConfiguration.maxSpokes {
            settingUp = action
            return
        }
        store.update { configuration in
            if configuration.wheel.contains(action.id) {
                configuration.wheel.removeAll { $0 == action.id }
            } else if configuration.wheel.count < SpokesConfiguration.maxSpokes {
                configuration.wheel.append(action.id)
            }
        }
    }

    private func createAction() {
        editing = Action(
            name: String(localized: "New action"),
            symbol: "sparkles",
            kind: .aiText(AITextAction(template: "Rewrite this. Tone: {{tone}}."))
        )
    }
}

private struct ActionRow: View {
    let action: Action
    let isOnWheel: Bool
    let onToggle: () -> Void
    let onEdit: () -> Void

    var body: some View {
        HStack(spacing: Spacing.small) {
            Image(systemName: action.symbol)
                .foregroundStyle(action.tint.color)
                .frame(width: 28, height: 28)
                .glassEffect(.regular.tint(action.tint.color.opacity(0.2)), in: .circle)
            VStack(alignment: .leading, spacing: 1) {
                Text(action.name)
                Group {
                    if action.detail.isEmpty { Text(action.kind.summary) } else { Text(action.detail) }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Edit", action: onEdit).buttonStyle(.borderless)
            Button(isOnWheel ? "Remove" : "Add", action: onToggle).buttonStyle(.borderless)
        }
    }
}

extension ActionKind {
    var summary: LocalizedStringKey {
        switch self {
        case .aiText(let ai):
            switch ai.input {
            case .voice: "AI · from your voice"
            case .selectionOrVoice: "AI · selected text or your voice"
            case .selection: ai.output == .preview ? "AI · preview" : "AI · replaces the text"
            }
        case .openURL: "Opens a link"
        case .runShortcut(let name): "Runs the shortcut “\(name)”"
        case .insertSnippet: "Inserts a snippet"
        case .runScript(let script): script.language == .shell ? "Runs a shell script" : "Runs an AppleScript"
        }
    }
}
