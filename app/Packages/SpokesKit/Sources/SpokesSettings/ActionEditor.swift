import SpokesCore
import SpokesDesignSystem
import SwiftUI

/// Edit one action. Works on a copy; Save hands it back.
struct ActionEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Action
    @State private var kind: KindChoice
    let onSave: (Action) -> Void
    let onDelete: () -> Void

    enum KindChoice: String, CaseIterable, Identifiable {
        case ai, url, shortcut, snippet, script
        var id: String { rawValue }
        var label: LocalizedStringKey {
            switch self {
            case .ai: "AI text"
            case .url: "Open link"
            case .shortcut: "Run shortcut"
            case .snippet: "Insert snippet"
            case .script: "Run script"
            }
        }
    }

    init(action: Action, onSave: @escaping (Action) -> Void, onDelete: @escaping () -> Void) {
        _draft = State(initialValue: action)
        _kind = State(initialValue: KindChoice(action.kind))
        self.onSave = onSave
        self.onDelete = onDelete
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    TextField("Name", text: $draft.name)
                    TextField("Description", text: $draft.detail, prompt: Text("A few words, shown on the wheel"))
                    HStack {
                        TextField("SF Symbol", text: $draft.symbol)
                        Image(systemName: draft.symbol)
                            .foregroundStyle(draft.tint.color)
                            .frame(width: 32, height: 32)
                            .glassEffect(.regular.tint(draft.tint.color.opacity(0.2)), in: .circle)
                    }
                    LabeledContent("Colour") {
                        TintPicker(selection: $draft.tint)
                    }
                    if !draft.isBuiltIn {
                        Picker("Type", selection: $kind) {
                            ForEach(KindChoice.allCases) { Text($0.label).tag($0) }
                        }
                        .onChange(of: kind) { _, new in draft.kind = new.defaultKind }
                    }
                }
                kindSection
            }
            .formStyle(.grouped)

            HStack {
                if !draft.isBuiltIn {
                    Button("Delete", role: .destructive) {
                        onDelete()
                        dismiss()
                    }
                }
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Save") {
                    onSave(draft)
                    dismiss()
                }
                .buttonStyle(.glassProminent)
                .tint(Brand.ember)
                .keyboardShortcut(.defaultAction)
                .disabled(draft.name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(Spacing.medium)
        }
        .frame(width: 520, height: 520)
    }

    @ViewBuilder
    private var kindSection: some View {
        switch draft.kind {
        case .aiText(let ai):
            Section {
                TextField("Instructions", text: aiBinding(ai, \.template), axis: .vertical)
                    .lineLimit(4...8)
                Picker("Works on", selection: aiBinding(ai, \.input)) {
                    Text("Selected text").tag(ActionInputSource.selection)
                    Text("Your voice").tag(ActionInputSource.voice)
                    Text("Selected text, or your voice if none").tag(ActionInputSource.selectionOrVoice)
                }
                Picker("Result", selection: aiBinding(ai, \.output)) {
                    Text("Replace the selection").tag(OutputMode.replace)
                    Text("Show it first").tag(OutputMode.preview)
                    Text("Copy it").tag(OutputMode.copy)
                }
            } footer: {
                Text("Use {{tone}} and {{language}} to follow the app's profile.")
            }
            setupSection(ai)
        case .openURL(let url):
            Section {
                TextField("Link", text: Binding(get: { url }, set: { draft.kind = .openURL($0) }))
            } footer: {
                Text(
                    "{{selection}} is replaced with the selected text, e.g. https://www.google.com/search?q={{selection}}"
                )
            }
        case .runShortcut(let name):
            Section {
                TextField("Shortcut name", text: Binding(get: { name }, set: { draft.kind = .runShortcut($0) }))
            } footer: {
                Text("The selected text is the shortcut's input.")
            }
        case .insertSnippet(let snippet):
            Section {
                TextField(
                    "Text", text: Binding(get: { snippet }, set: { draft.kind = .insertSnippet($0) }), axis: .vertical
                )
                .lineLimit(3...8)
            }
        case .runScript(let script):
            Section {
                Picker("Language", selection: scriptBinding(script, \.language)) {
                    Text("Shell (zsh)").tag(ScriptAction.Language.shell)
                    Text("AppleScript").tag(ScriptAction.Language.appleScript)
                }
                TextField("Script", text: scriptBinding(script, \.source), axis: .vertical)
                    .font(.body.monospaced())
                    .lineLimit(4...10)
                Picker("Output", selection: scriptBinding(script, \.output)) {
                    Text("Replace the selection").tag(OutputMode.replace)
                    Text("Show it first").tag(OutputMode.preview)
                    Text("Copy it").tag(OutputMode.copy)
                }
            } footer: {
                Text("The selection arrives on standard input and in $SPOKES_SELECTION.")
            }
        }
    }

    /// The questions the action asks once, and the answers given so far.
    @ViewBuilder
    private func setupSection(_ ai: AITextAction) -> some View {
        Section {
            if !draft.isBuiltIn {
                ForEach(SetupQuestion.askable) { question in
                    Toggle(question.title, isOn: askBinding(ai, question))
                }
            }
            ForEach(draft.setupQuestions) { question in
                SetupAnswerPicker(question: question, answer: answerBinding(ai, question))
            }
        } header: {
            Text(draft.isBuiltIn ? "Setup" : "Ask before the first run")
        } footer: {
            Text("Spokes asks these once, the first time you use the action or add it to the wheel.")
        }
    }

    private func askBinding(_ ai: AITextAction, _ question: SetupQuestion) -> Binding<Bool> {
        Binding(
            get: { ai.setup.contains(question) },
            set: { isOn in
                var copy = ai
                if isOn {
                    copy.setup = SetupQuestion.askable.filter { copy.setup.contains($0) || $0 == question }
                } else {
                    copy.setup.removeAll { $0 == question }
                }
                draft.kind = .aiText(copy)
            }
        )
    }

    private func answerBinding(_ ai: AITextAction, _ question: SetupQuestion) -> Binding<String?> {
        Binding(
            get: { ai.parameters[question.rawValue] },
            set: { value in
                guard case .aiText(var copy) = draft.kind else { return }
                copy.parameters[question.rawValue] = value
                draft.kind = .aiText(copy)
            }
        )
    }

    private func aiBinding<Value>(_ ai: AITextAction, _ keyPath: WritableKeyPath<AITextAction, Value>) -> Binding<Value>
    {
        Binding(
            get: { ai[keyPath: keyPath] },
            set: { value in
                var copy = ai
                copy[keyPath: keyPath] = value
                draft.kind = .aiText(copy)
            }
        )
    }

    private func scriptBinding<Value>(_ script: ScriptAction, _ keyPath: WritableKeyPath<ScriptAction, Value>)
        -> Binding<Value>
    {
        Binding(
            get: { script[keyPath: keyPath] },
            set: { value in
                var copy = script
                copy[keyPath: keyPath] = value
                draft.kind = .runScript(copy)
            }
        )
    }
}

extension ActionEditor.KindChoice {
    init(_ kind: ActionKind) {
        switch kind {
        case .aiText: self = .ai
        case .openURL: self = .url
        case .runShortcut: self = .shortcut
        case .insertSnippet: self = .snippet
        case .runScript: self = .script
        }
    }

    var defaultKind: ActionKind {
        switch self {
        case .ai: .aiText(AITextAction(template: "Rewrite this. Tone: {{tone}}."))
        case .url: .openURL("https://www.google.com/search?q={{selection}}")
        case .shortcut: .runShortcut("")
        case .snippet: .insertSnippet("")
        case .script: .runScript(ScriptAction(language: .shell, source: "tr '[:lower:]' '[:upper:]'"))
        }
    }
}
