import AppKit
import SpokesCore

/// What an action produced so far.
public enum ActionUpdate: Sendable, Equatable {
    /// The text so far, for streaming actions.
    case progress(String)
    /// The final text (nil when the action only had a side effect) and where it goes.
    case finished(text: String?, output: OutputMode)
}

/// Everything an action needs to run.
public struct ActionInput: Sendable {
    public let selection: TextSelection?
    /// What the user said, for voice actions. When set, it is the text the action works on.
    public let dictation: String?
    public let context: AppContext
    public let profile: Profile

    public init(selection: TextSelection?, dictation: String? = nil, context: AppContext, profile: Profile) {
        self.selection = selection
        self.dictation = dictation
        self.context = context
        self.profile = profile
    }

    /// The text an AI action transforms.
    var text: String { dictation ?? selection?.text ?? "" }
}

/// Runs any action kind. The caller applies the output (replace, copy, preview).
@MainActor
public final class ActionEngine {
    private let intelligence: IntelligenceServing
    private let workspace: NSWorkspace

    public init(intelligence: IntelligenceServing, workspace: NSWorkspace = .shared) {
        self.intelligence = intelligence
        self.workspace = workspace
    }

    public func run(_ action: Action, input: ActionInput) -> AsyncThrowingStream<ActionUpdate, Error> {
        if action.requiresSelection && (input.selection?.text.isEmpty ?? true) && input.dictation == nil {
            return .single(error: SpokesError.noSelection)
        }
        Log.actions.info("Running action \(action.id, privacy: .public)")
        switch action.kind {
        case .aiText(let ai):
            return runAI(ai, actionID: action.id, input: input)
        case .openURL(let template):
            let selection = input.selection?.text ?? ""
            let encoded = selection.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            guard let url = URL(string: template.replacingOccurrences(of: "{{selection}}", with: encoded)) else {
                return .single(
                    error: SpokesError.server(
                        code: "invalid_url", message: String(localized: "That link is not valid."))
                )
            }
            workspace.open(url)
            return .single { .finished(text: nil, output: .copy) }
        case .runShortcut(let name):
            return .single {
                let output = try await ProcessRunner.run(
                    "/usr/bin/shortcuts", arguments: ["run", name, "--output-path", "-"], input: input.selection?.text
                )
                return .finished(text: output.isEmpty ? nil : output, output: .preview)
            }
        case .insertSnippet(let snippet):
            return .single {
                .finished(text: PromptTemplate.render(snippet, values: input.profile.templateValues), output: .replace)
            }
        case .runScript(let script):
            return .single {
                let output = try await Self.runScript(script, selection: input.selection?.text ?? "")
                return .finished(text: output.isEmpty ? nil : output, output: script.output)
            }
        }
    }

    private func runAI(_ ai: AITextAction, actionID: UUID, input: ActionInput) -> AsyncThrowingStream<
        ActionUpdate, Error
    > {
        let request = IntelligenceRequest(
            actionID: actionID,
            instruction: PromptTemplate.instruction(for: ai, profile: input.profile),
            input: input.text,
            context: input.context
        )
        let events = intelligence.run(request)
        return AsyncThrowingStream { continuation in
            let task = Task {
                var text = ""
                do {
                    for try await event in events {
                        switch event {
                        case .delta(let delta):
                            text += delta
                            continuation.yield(.progress(HumanText.clean(text)))
                        case .finished:
                            continuation.yield(.finished(text: HumanText.clean(text), output: ai.output))
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private static func runScript(_ script: ScriptAction, selection: String) async throws -> String {
        switch script.language {
        case .shell:
            try await ProcessRunner.run(
                "/bin/zsh", arguments: ["-c", script.source], input: selection,
                environment: ["SPOKES_SELECTION": selection]
            )
        case .appleScript:
            try await ProcessRunner.run(
                "/usr/bin/osascript", arguments: ["-e", script.source, selection]
            )
        }
    }
}

extension AsyncThrowingStream where Failure == Error {
    /// A stream with one element produced by `work`.
    static func single(_ work: @escaping @Sendable () async throws -> Element) -> Self {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    continuation.yield(try await work())
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    static func single(error: Error) -> Self {
        AsyncThrowingStream { $0.finish(throwing: error) }
    }
}
