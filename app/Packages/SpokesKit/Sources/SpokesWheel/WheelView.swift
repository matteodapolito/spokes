import SpokesDesignSystem
import SwiftUI

/// The wheel: a small Liquid Glass disc split into slices (a coloured icon on each, the
/// highlighted one filled with its colour), with a pill under it naming what the highlighted
/// slice does. Then the result card in the same place.
struct WheelView: View {
    @Bindable var model: WheelModel
    @Namespace private var glass
    @FocusState private var isFocused: Bool
    /// The highlight's middle angle, unwrapped so it always slides the short way round.
    @State private var highlightAngle: Double = 0

    /// The panel: room for the disc and for the result card that replaces it.
    static let size: CGFloat = 400
    private let outerRadius: CGFloat = 88
    private let innerRadius: CGFloat = 34
    /// How far the highlighted slice reaches past the disc.
    private let lift: CGFloat = 3

    var body: some View {
        ZStack {
            switch model.phase {
            case .choosing:
                wheel
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            case .setup(let setup):
                ActionSetupFlow(
                    name: setup.name, symbol: setup.symbol, tint: setup.tint, questions: setup.questions,
                    answers: setup.answers
                ) { answers in
                    model.onSetupFinished?(answers)
                } onCancel: {
                    model.onCancel?()
                }
                .glassEffect(.regular, in: .rect(cornerRadius: Radius.large))
                .transition(.scale(scale: 0.9).combined(with: .opacity))
            case .listening(let listening):
                ListeningCard(listening: listening) { model.onFinishListening?() }
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
            case .working(let title, let text):
                ResultCard(title: title, text: text, isWorking: true, canReplace: false, onCommand: nil)
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
            case .result(let title, let text, let canReplace):
                ResultCard(title: title, text: text, isWorking: false, canReplace: canReplace) { command in
                    model.onResult?(command)
                }
                .transition(.scale(scale: 0.9).combined(with: .opacity))
            case .message(let symbol, let text):
                MessageBubble(symbol: symbol, text: text)
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
            }
        }
        .frame(width: Self.size, height: Self.size)
        .animation(Motion.surface, value: model.phase)
        .focusable()
        .focusEffectDisabled()
        .focused($isFocused)
        .onAppear { isFocused = true }
        .onKeyPress(.escape) {
            model.onCancel?()
            return .handled
        }
        .onKeyPress(.return) {
            handleReturn()
            return .handled
        }
        .onKeyPress(.rightArrow) {
            model.moveHighlight(by: 1); return .handled
        }
        .onKeyPress(.downArrow) {
            model.moveHighlight(by: 1); return .handled
        }
        .onKeyPress(.leftArrow) {
            model.moveHighlight(by: -1); return .handled
        }
        .onKeyPress(.upArrow) {
            model.moveHighlight(by: -1); return .handled
        }
        .onKeyPress(characters: .decimalDigits) { press in
            guard model.phase == .choosing, let digit = Int(press.characters), digit > 0 else { return .ignored }
            model.select(index: digit - 1)
            return .handled
        }
    }

    private var center: CGPoint { CGPoint(x: Self.size / 2, y: Self.size / 2) }

    private var geometry: WheelGeometry {
        WheelGeometry(
            count: model.items.count, center: center,
            radius: (innerRadius + outerRadius) / 2 + 2, deadZone: innerRadius - 6
        )
    }

    private var span: Double { 2 * .pi / Double(max(model.items.count, 1)) }

    private var wheel: some View {
        ZStack {
            Circle()
                .fill(.clear)
                .frame(width: outerRadius * 2, height: outerRadius * 2)
                .glassEffect(.regular.interactive(), in: .circle)
                .glassEffectID("disc", in: glass)
            dividers
            if let index = model.highlighted, model.items.indices.contains(index) {
                highlight(index: index)
                    .transition(.opacity)
            }
            ForEach(Array(model.items.enumerated()), id: \.element.id) { index, item in
                label(item, isHighlighted: model.highlighted == index)
                    .position(geometry.position(of: index))
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(item.name)
                    .accessibilityHint(item.detail)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { model.select(index: index) }
            }
            hub
            pill
                .position(x: center.x, y: center.y + outerRadius + lift + 24)
        }
        .frame(width: Self.size, height: Self.size)
        .contentShape(.circle.inset(by: Self.size / 2 - outerRadius - lift))
        .onChange(of: model.highlighted) { old, new in
            guard let new else { return }
            let target = geometry.angle(of: new)
            guard old != nil else {
                var jump = Transaction()
                jump.disablesAnimations = true
                withTransaction(jump) { highlightAngle = target }
                return
            }
            // Pick the equivalent angle nearest the current one.
            let turns = ((highlightAngle - target) / (2 * .pi)).rounded()
            withAnimation(Motion.highlight) { highlightAngle = target + turns * 2 * .pi }
        }
        .onContinuousHover(coordinateSpace: .local) { phase in
            if case .active(let location) = phase {
                let index = geometry.index(at: location)
                withAnimation(Motion.highlight) { model.setHighlight(index) }
            }
        }
        .onTapGesture { location in
            if let index = geometry.index(at: location) {
                model.select(index: index)
            } else {
                model.onCancel?()
            }
        }
    }

    /// Hairlines between slices.
    private var dividers: some View {
        Path { path in
            guard model.items.count > 1 else { return }
            for index in model.items.indices {
                let angle = geometry.angle(of: index) + span / 2
                let direction = CGPoint(x: sin(angle), y: -cos(angle))
                path.move(to: CGPoint(x: center.x + direction.x * innerRadius, y: center.y + direction.y * innerRadius))
                path.addLine(
                    to: CGPoint(x: center.x + direction.x * outerRadius, y: center.y + direction.y * outerRadius))
            }
        }
        .stroke(.primary.opacity(0.12), lineWidth: 1)
        .allowsHitTesting(false)
    }

    /// The highlighted slice, filled with its colour. One shape that slides between slices.
    private func highlight(index: Int) -> some View {
        let middle = highlightAngle
        let color = model.items[index].tint.color
        return RingSector(
            startAngle: .radians(middle - span / 2), endAngle: .radians(middle + span / 2),
            innerRadius: innerRadius, outerRadius: outerRadius + lift, gap: model.items.count > 1 ? 3 : 0
        )
        .fill(color.gradient)
        .shadow(color: color.opacity(0.35), radius: 10)
        .opacity(model.items[index].isEnabled ? 1 : 0.35)
        .allowsHitTesting(false)
    }

    private func label(_ item: WheelItem, isHighlighted: Bool) -> some View {
        Image(systemName: item.symbol)
            .font(.system(size: 18, weight: .semibold))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(isHighlighted ? Color.white : item.tint.color)
            .scaleEffect(isHighlighted ? 1.1 : 1)
            .opacity(item.isEnabled ? 1 : 0.35)
            .allowsHitTesting(false)
    }

    /// The centre: a quiet mark where the pointer started.
    private var hub: some View {
        SpokesMark()
            .frame(width: 18, height: 18)
            .opacity(0.7)
            .frame(width: (innerRadius - 4) * 2, height: (innerRadius - 4) * 2)
            .background(.black.opacity(0.16), in: .circle)
            .overlay(Circle().strokeBorder(.primary.opacity(0.1), lineWidth: 1))
            .allowsHitTesting(false)
    }

    /// Under the disc: the highlighted action's name and description, or the app you're in.
    @ViewBuilder
    private var pill: some View {
        let item = model.highlightedItem
        if item != nil || model.contextLabel != nil {
            VStack(spacing: 1) {
                if let item {
                    Text(item.name)
                        .font(.caption.weight(.semibold))
                    if !item.detail.isEmpty {
                        Text(item.detail)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                } else if let context = model.contextLabel {
                    Text(context)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .glassEffect(.regular, in: .capsule)
            .contentTransition(.opacity)
            .animation(Motion.highlight, value: model.highlighted)
            .allowsHitTesting(false)
        }
    }

    private func handleReturn() {
        switch model.phase {
        case .choosing: model.selectHighlighted()
        case .result(_, _, let canReplace): model.onResult?(canReplace ? .replace : .copy)
        case .listening(let listening) where !listening.isPreparing: model.onFinishListening?()
        case .setup, .listening, .working, .message: break
        }
    }
}

/// The streamed result with its commands.
private struct ResultCard: View {
    let title: String
    let text: String
    let isWorking: Bool
    let canReplace: Bool
    let onCommand: ((ResultCommand) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            HStack(spacing: Spacing.xSmall) {
                if isWorking {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Brand.ember)
                }
                Text(title).font(.headline)
                Spacer()
            }
            ScrollView {
                Text(text.isEmpty ? " " : text)
                    .font(.body)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentTransition(.interpolate)
            }
            .frame(maxHeight: 200)
            .defaultScrollAnchor(.bottom)

            if let onCommand, !isWorking {
                HStack {
                    Spacer()
                    Button("Copy") { onCommand(.copy) }
                        .keyboardShortcut("c", modifiers: .command)
                        .buttonStyle(.glass)
                    if canReplace {
                        Button("Replace") { onCommand(.replace) }
                            .buttonStyle(.glassProminent)
                            .tint(Brand.ember)
                    }
                }
            }
        }
        .padding(Spacing.medium)
        .frame(width: 360)
        .glassEffect(.regular, in: .rect(cornerRadius: Radius.large))
    }
}

/// A voice action listening: what was heard so far, the level, and Done.
private struct ListeningCard: View {
    let listening: WheelListening
    let onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            HStack(spacing: Spacing.xSmall) {
                Image(systemName: listening.symbol)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 22, height: 22)
                    .background(listening.tint.color.gradient, in: .circle)
                    .symbolEffect(.pulse, isActive: !listening.isPreparing)
                Text(listening.name)
                    .font(.headline)
                Spacer()
                if listening.isPreparing {
                    ProgressView().controlSize(.small)
                } else {
                    LevelMeter(level: listening.level, tint: listening.tint.color)
                }
            }
            Group {
                if listening.isPreparing {
                    Text("Getting ready…")
                        .foregroundStyle(.secondary)
                } else if listening.transcript.isEmpty {
                    Text("Listening. Start speaking…")
                        .foregroundStyle(.secondary)
                } else {
                    ScrollView {
                        Text(listening.transcript)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentTransition(.interpolate)
                    }
                    .frame(maxHeight: 140)
                    .defaultScrollAnchor(.bottom)
                }
            }
            .font(.body)
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack {
                Text("Return or force click when you're done")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                Spacer()
                Button("Done", action: onDone)
                    .buttonStyle(.glassProminent)
                    .tint(listening.tint.color)
                    .disabled(listening.isPreparing)
            }
        }
        .padding(Spacing.medium)
        .frame(width: 360)
        .glassEffect(.regular, in: .rect(cornerRadius: Radius.large))
        .animation(Motion.surface, value: listening.isPreparing)
    }
}

private struct MessageBubble: View {
    let symbol: String
    let text: String

    var body: some View {
        Label(text, systemImage: symbol)
            .font(.callout.weight(.medium))
            .padding(.horizontal, Spacing.medium)
            .padding(.vertical, Spacing.small)
            .glassEffect(.regular, in: .capsule)
    }
}
