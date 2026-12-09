import SpokesCore
import SpokesDesignSystem
import SwiftUI

/// The setup flow in a sheet: shown when an action with unanswered questions joins the wheel.
struct ActionSetupSheet: View {
    @Environment(\.dismiss) private var dismiss
    let action: Action
    let onFinish: ([String: String]) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ActionSetupFlow(
                name: action.name, symbol: action.symbol, tint: action.tint, questions: action.pendingSetup,
                answers: answers
            ) { answers in
                onFinish(answers)
                dismiss()
            } onCancel: {
                dismiss()
            }
            .padding(Spacing.small)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            .padding([.horizontal, .bottom], Spacing.medium)
        }
    }

    private var answers: [String: String] {
        if case .aiText(let ai) = action.kind { return ai.parameters }
        return [:]
    }
}

/// One setup answer in the action editor: the same choices as the setup flow, plus Other.
struct SetupAnswerPicker: View {
    let question: SetupQuestion
    @Binding var answer: String?
    @State private var isOther = false
    @State private var otherText = ""

    private static let otherTag = "@other"
    private static let unsetTag = ""

    var body: some View {
        Picker(question.title, selection: selection) {
            if answer == nil {
                Text("Ask on first use").tag(Self.unsetTag)
            }
            ForEach(question.options) { option in
                Text(option.label).tag(option.value)
            }
            if question.allowsOther {
                Text("Other…").tag(Self.otherTag)
            }
        }
        .onAppear(perform: sync)
        if isOther {
            TextField(question.title, text: $otherText, prompt: Text("Your answer"))
                .onSubmit { commitOther() }
                .onChange(of: otherText) { commitOther() }
        }
    }

    private var selection: Binding<String> {
        Binding(
            get: {
                if isOther { return Self.otherTag }
                return answer ?? Self.unsetTag
            },
            set: { value in
                switch value {
                case Self.otherTag:
                    isOther = true
                    commitOther()
                case Self.unsetTag:
                    isOther = false
                    answer = nil
                default:
                    isOther = false
                    answer = value
                }
            }
        )
    }

    private func sync() {
        guard let answer else { return }
        if !question.options.contains(where: { $0.value == answer }) {
            isOther = true
            otherText = answer
        }
    }

    private func commitOther() {
        let text = otherText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty { answer = text }
    }
}
