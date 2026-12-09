import SpokesCore
import SwiftUI

/// The few questions an action asks before its first run, one at a time: pick an answer and
/// the next question appears. "Other" lets the user type their own. Used on the wheel and in
/// Settings, so it is sized for the wheel's card.
public struct ActionSetupFlow: View {
    private let name: String
    private let symbol: String
    private let tint: ActionTint
    private let questions: [SetupQuestion]
    private let onFinish: ([String: String]) -> Void
    private let onCancel: () -> Void

    @State private var answers: [String: String]
    @State private var step = 0
    @State private var isTypingOther = false
    @State private var otherText = ""
    @FocusState private var isOtherFocused: Bool
    @FocusState private var isFocused: Bool

    public init(
        name: String,
        symbol: String,
        tint: ActionTint,
        questions: [SetupQuestion],
        answers: [String: String] = [:],
        onFinish: @escaping ([String: String]) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.name = name
        self.symbol = symbol
        self.tint = tint
        self.questions = questions
        self.onFinish = onFinish
        self.onCancel = onCancel
        _answers = State(initialValue: answers)
    }

    private var question: SetupQuestion? {
        questions.indices.contains(step) ? questions[step] : nil
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            header
            if let question {
                Text(question.prompt)
                    .font(.title3.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                    .id(question)
                    .transition(.push(from: .trailing))
                options(for: question)
                    .id(question.rawValue + "options")
                    .transition(.push(from: .trailing))
            }
        }
        .padding(Spacing.medium)
        .frame(width: 340, alignment: .leading)
        .animation(Motion.step, value: step)
        .animation(Motion.step, value: isTypingOther)
        // Focused so number keys pick answers; Esc reaches the surface that hosts the flow.
        .focusable(!isTypingOther)
        .focusEffectDisabled()
        .focused($isFocused)
        .onAppear { isFocused = true }
        .onKeyPress(.escape) {
            onCancel()
            return .handled
        }
        .onKeyPress(characters: .decimalDigits) { press in
            guard !isTypingOther, let question, let digit = Int(press.characters), digit > 0 else { return .ignored }
            let options = question.options
            guard options.indices.contains(digit - 1) else { return .ignored }
            choose(options[digit - 1].value)
            return .handled
        }
    }

    private var header: some View {
        HStack(spacing: Spacing.xSmall) {
            Image(systemName: symbol)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(tint.color.gradient, in: .circle)
            Text("Set up \(name)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer()
            if questions.count > 1 {
                StepDots(count: questions.count, current: step, tint: tint.color)
            }
        }
    }

    private func options(for question: SetupQuestion) -> some View {
        VStack(spacing: Spacing.xxSmall) {
            ForEach(Array(question.options.enumerated()), id: \.element.id) { index, option in
                SetupOptionRow(
                    label: option.label,
                    shortcut: index < 9 ? index + 1 : nil,
                    isSelected: answers[question.rawValue] == option.value,
                    tint: tint.color
                ) {
                    choose(option.value)
                }
            }
            if question.allowsOther {
                if isTypingOther {
                    HStack(spacing: Spacing.xSmall) {
                        TextField("Your answer", text: $otherText)
                            .textFieldStyle(.roundedBorder)
                            .focused($isOtherFocused)
                            .onSubmit(submitOther)
                        Button("Next", action: submitOther)
                            .buttonStyle(.glassProminent)
                            .tint(tint.color)
                            .disabled(otherText.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    .padding(.top, Spacing.xxSmall)
                } else {
                    SetupOptionRow(
                        label: String(localized: "Other…"),
                        shortcut: nil,
                        isSelected: isCustom(question),
                        tint: tint.color
                    ) {
                        otherText = isCustom(question) ? answers[question.rawValue] ?? "" : ""
                        isTypingOther = true
                        isOtherFocused = true
                    }
                }
            }
            if step > 0 {
                Button("Back") { go(to: step - 1) }
                    .buttonStyle(.borderless)
                    .font(.caption)
                    .padding(.top, Spacing.xxSmall)
            }
        }
    }

    private func isCustom(_ question: SetupQuestion) -> Bool {
        guard let answer = answers[question.rawValue] else { return false }
        return !question.options.contains { $0.value == answer }
    }

    private func submitOther() {
        let text = otherText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        choose(text)
    }

    private func choose(_ value: String) {
        guard let question else { return }
        answers[question.rawValue] = value
        if step + 1 < questions.count {
            go(to: step + 1)
        } else {
            onFinish(answers)
        }
    }

    private func go(to newStep: Int) {
        isTypingOther = false
        isFocused = true
        otherText = ""
        step = newStep
    }
}

/// One answer: a full-width row that lights up on hover, with its number key.
private struct SetupOptionRow: View {
    let label: String
    let shortcut: Int?
    let isSelected: Bool
    let tint: Color
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.xSmall) {
                Text(label)
                    .lineLimit(1)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(tint)
                } else if let shortcut {
                    Text("\(shortcut)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, Spacing.small)
            .padding(.vertical, Spacing.xSmall)
            .background(
                RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
                    .fill(isHovered || isSelected ? tint.opacity(0.16) : Color.primary.opacity(0.05))
            )
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(Motion.highlight, value: isHovered)
    }
}

/// Progress through a short flow.
public struct StepDots: View {
    private let count: Int
    private let current: Int
    private let tint: Color

    public init(count: Int, current: Int, tint: Color) {
        self.count = count
        self.current = current
        self.tint = tint
    }

    public var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index <= current ? tint : Color.primary.opacity(0.15))
                    .frame(width: index == current ? 14 : 6, height: 6)
            }
        }
        .animation(Motion.step, value: current)
        .accessibilityElement()
        .accessibilityLabel(Text("Step \(current + 1) of \(count)"))
    }
}

/// A few bars that follow the microphone's level.
public struct LevelMeter: View {
    private let level: Float
    private let tint: Color
    private let weights: [Float] = [0.55, 0.8, 1, 0.8, 0.55]

    public init(level: Float, tint: Color) {
        self.level = level
        self.tint = tint
    }

    public var body: some View {
        HStack(spacing: 3) {
            ForEach(weights.indices, id: \.self) { index in
                Capsule()
                    .fill(tint.gradient)
                    .frame(width: 4, height: 6 + CGFloat(level * weights[index]) * 18)
            }
        }
        .frame(height: 24)
        .animation(.easeOut(duration: 0.12), value: level)
        .accessibilityHidden(true)
    }
}
