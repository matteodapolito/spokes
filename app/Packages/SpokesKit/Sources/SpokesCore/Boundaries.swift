import Foundation

// Protocols for every system or network boundary (AGENTS.md: "Protocols at the boundaries").
// Live implementations live in feature modules; tests use fakes.

/// Reads and writes the selection in the frontmost app.
@MainActor
public protocol TextBridging: AnyObject {
    func readSelection(in context: AppContext) async -> TextSelection?
    func replaceSelection(with text: String, in context: AppContext) async throws
    func copy(_ text: String)
    func insert(_ text: String, in context: AppContext) async throws
}

/// Physical feedback, e.g. the trackpad's tap when the wheel's highlight moves.
@MainActor
public protocol HapticPerforming: AnyObject {
    func tick()
}

/// Listens to the microphone and transcribes on the Mac. Audio never leaves the device.
@MainActor
public protocol SpeechCapturing: AnyObject {
    /// Start listening in `languageIdentifier` (a locale like "it-IT"; nil for the system's).
    /// The stream ends after `finish()` with the last transcript, or throws.
    func start(languageIdentifier: String?) -> AsyncThrowingStream<SpeechUpdate, Error>
    /// Stop listening and finish transcribing what was said.
    func finish()
    /// Stop and drop everything.
    func cancel()
}

public enum SpeechUpdate: Sendable, Equatable {
    /// Getting the microphone and the language model ready (it may download once).
    case preparing
    /// The transcript so far and the input level, 0...1.
    case listening(transcript: String, level: Float)
}

/// Describes where the user is.
@MainActor
public protocol ContextProviding: AnyObject {
    func currentContext() -> AppContext
}

/// Produces text from an AI action, streamed.
public protocol IntelligenceServing: Sendable {
    func run(_ request: IntelligenceRequest) -> AsyncThrowingStream<IntelligenceEvent, Error>
}

public struct IntelligenceRequest: Sendable, Equatable {
    public let actionID: UUID
    public let instruction: String
    public let input: String
    public let context: AppContext

    public init(actionID: UUID, instruction: String, input: String, context: AppContext) {
        self.actionID = actionID
        self.instruction = instruction
        self.input = input
        self.context = context
    }
}

public enum IntelligenceEvent: Sendable, Equatable {
    case delta(String)
    case finished
}

/// Errors any feature may surface to the user.
public enum SpokesError: LocalizedError, Equatable, Sendable {
    /// No AI provider is connected (no key, or no model picked).
    case aiNotSetUp
    /// The provider refused the key.
    case aiKeyRejected(provider: String)
    /// The provider is limiting requests, or the account is out of credit.
    case aiRateLimited(provider: String)
    case noSelection
    case permissionMissing
    case microphoneDenied
    case speechUnavailable
    case nothingHeard
    case server(code: String, message: String)
    case network
    case cancelled

    public var errorDescription: String? {
        switch self {
        case .aiNotSetUp: String(localized: "Connect your AI in Settings to use AI actions.")
        case .aiKeyRejected(let provider):
            String(localized: "\(provider) rejected your API key. Check it in Settings › AI.")
        case .aiRateLimited(let provider):
            String(localized: "\(provider) is limiting requests or your account is out of credit. Try again shortly.")
        case .noSelection: String(localized: "Select some text first.")
        case .permissionMissing: String(localized: "Spokes needs Accessibility access to do this.")
        case .microphoneDenied: String(localized: "Allow the microphone for Spokes in System Settings.")
        case .speechUnavailable: String(localized: "Dictation isn't available for this language on this Mac.")
        case .nothingHeard: String(localized: "I didn't hear anything.")
        case .server(_, let message): message
        case .network: String(localized: "Spokes could not reach the internet.")
        case .cancelled: String(localized: "Cancelled.")
        }
    }
}

/// Keeps Spokes up to date from the update feed published with each GitHub Release.
/// Implementations are `@Observable`, so views that read these properties follow them.
@MainActor
public protocol AppUpdating: AnyObject {
    /// False in development builds, which never update themselves.
    var isAvailable: Bool { get }
    /// False while a check or an update is in progress.
    var canCheckForUpdates: Bool { get }
    var automaticallyChecksForUpdates: Bool { get set }
    var automaticallyDownloadsUpdates: Bool { get set }
    /// Offer pre-releases (`x.y.z-beta.n`) as well as releases.
    var receivesBetaUpdates: Bool { get set }
    var lastUpdateCheckDate: Date? { get }
    /// The version of an update found by a background check that the user hasn't seen yet.
    var pendingUpdateVersion: String? { get }
    /// Checks now and shows the result, including "you're up to date".
    func checkForUpdates()
}
