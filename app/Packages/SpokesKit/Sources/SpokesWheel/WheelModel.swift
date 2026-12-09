import Foundation
import Observation
import SpokesCore

/// One spoke as the wheel shows it.
public struct WheelItem: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let symbol: String
    public let tint: ActionTint
    public let detail: String
    /// False when the spoke cannot run here (e.g. it needs selected text and there is none).
    public let isEnabled: Bool

    public init(id: UUID, name: String, symbol: String, tint: ActionTint, detail: String, isEnabled: Bool) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.tint = tint
        self.detail = detail
        self.isEnabled = isEnabled
    }
}

/// The questions an action asks before its first run, shown on the wheel.
public struct WheelSetup: Equatable, Sendable {
    public let name: String
    public let symbol: String
    public let tint: ActionTint
    public let questions: [SetupQuestion]
    public let answers: [String: String]

    public init(name: String, symbol: String, tint: ActionTint, questions: [SetupQuestion], answers: [String: String]) {
        self.name = name
        self.symbol = symbol
        self.tint = tint
        self.questions = questions
        self.answers = answers
    }
}

/// A voice action listening, shown on the wheel.
public struct WheelListening: Equatable, Sendable {
    public let name: String
    public let symbol: String
    public let tint: ActionTint
    /// Getting the microphone and speech model ready.
    public var isPreparing: Bool
    public var transcript: String
    public var level: Float

    public init(name: String, symbol: String, tint: ActionTint) {
        self.name = name
        self.symbol = symbol
        self.tint = tint
        self.isPreparing = true
        self.transcript = ""
        self.level = 0
    }
}

/// What the wheel surface shows.
public enum WheelPhase: Equatable, Sendable {
    case choosing
    /// The action's setup questions, before its first run.
    case setup(WheelSetup)
    /// A voice action is listening.
    case listening(WheelListening)
    /// An action is running; `text` grows while the result streams in.
    case working(title: String, text: String)
    /// A finished result waiting for Replace or Copy.
    case result(title: String, text: String, canReplace: Bool)
    case message(symbol: String, text: String)
}

public enum ResultCommand: Sendable {
    case replace
    case copy
}

/// State of the wheel surface, driven by `WheelPresenter` and the app coordinator.
@MainActor
@Observable
public final class WheelModel {
    public internal(set) var items: [WheelItem] = []
    public internal(set) var contextLabel: String?
    public private(set) var highlighted: Int?
    public var phase: WheelPhase = .choosing
    /// Called when the highlight lands on another spoke (the presenter plays a haptic tap).
    var onHighlightChange: (() -> Void)?

    var onSelect: ((WheelItem) -> Void)?
    var onCancel: (() -> Void)?
    var onResult: ((ResultCommand) -> Void)?
    var onSetupFinished: (([String: String]) -> Void)?
    var onFinishListening: (() -> Void)?

    public init() {}

    func select(index: Int) {
        guard items.indices.contains(index), items[index].isEnabled else { return }
        onSelect?(items[index])
    }

    func selectHighlighted() {
        if let highlighted { select(index: highlighted) }
    }

    func moveHighlight(by step: Int) {
        guard !items.isEmpty else { return }
        let start = highlighted ?? (step > 0 ? -1 : 0)
        setHighlight((start + step + items.count) % items.count)
    }

    func setHighlight(_ index: Int?) {
        guard index != highlighted else { return }
        highlighted = index
        if index != nil { onHighlightChange?() }
    }

    func resetHighlight() {
        highlighted = nil
    }

    var highlightedItem: WheelItem? {
        highlighted.flatMap { items.indices.contains($0) ? items[$0] : nil }
    }
}
