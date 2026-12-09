import AppKit
import Observation
import SpokesActions
import SpokesContext
import SpokesCore
import SpokesSettings
import SpokesWheel

/// The one flow the app exists for: trigger → context → selection → wheel → action → output.
@MainActor
final class AppCoordinator {
    private let environment: AppEnvironment
    private let windows: WindowRouter
    private var session: WheelSession?
    private var running: Task<Void, Never>?

    init(environment: AppEnvironment, windows: WindowRouter) {
        self.environment = environment
        self.windows = windows
    }

    func start() {
        let env = environment
        env.triggers.onTrigger = { [weak self] event in self?.open(at: event) }
        env.triggers.hasSelection = { [weak self] in
            guard let self else { return true }
            // While listening, a force click means "done", wherever the pointer is.
            return self.isListening || self.environment.textBridge.hasAccessibilitySelection()
        }
        // The click under a force click moves the caret; put the selection back at once.
        env.triggers.onForceClickEnded = { [weak self] in self?.reassertSelectionWhenRead() }
        env.wheel.onSelect = { [weak self] item in self?.run(item) }
        env.wheel.onSetupFinished = { [weak self] answers in self?.finishSetup(answers) }
        env.wheel.onFinishListening = { [weak env] in env?.voice.finish() }
        env.wheel.onResult = { [weak self] command in self?.apply(command) }
        env.wheel.onDismiss = { [weak self] in self?.cancel() }
        env.permissions.onGranted = { [weak env] in env?.triggers.restart() }
        env.permissions.startPolling()
        env.triggers.apply(env.configuration.configuration.triggers)
        observeTriggerSettings()

        if !env.configuration.configuration.hasCompletedOnboarding {
            windows.showOnboarding()
        }
    }

    // MARK: - Wheel

    private func open(at event: TriggerEvent) {
        if environment.wheel.isVisible {
            if isListening {
                environment.voice.finish()
            } else {
                environment.wheel.dismiss()
            }
            return
        }
        let context = environment.context.currentContext()
        let resolution = WheelResolver.resolve(environment.configuration.configuration, for: context)
        Task {
            let selection = await environment.textBridge.readSelection(in: context)
            let hasText = !(selection?.text.isEmpty ?? true)
            session = WheelSession(
                context: context, selection: selection, profile: resolution.profile, actions: resolution.actions
            )
            let items = resolution.actions.map {
                WheelItem(
                    id: $0.id, name: $0.name, symbol: $0.symbol, tint: $0.tint, detail: $0.detail,
                    isEnabled: hasText || !$0.requiresSelection
                )
            }
            let label = resolution.profile.isDefault ? context.appName : resolution.profile.name
            environment.wheel.hapticsEnabled = environment.configuration.configuration.hapticsEnabled
            environment.wheel.show(items: items, contextLabel: label, at: event.location)
        }
    }

    /// The selection is read asynchronously when the wheel opens; reassert it once it is.
    private func reassertSelectionWhenRead() {
        Task {
            for _ in 0..<20 where session == nil {
                try? await Task.sleep(for: .milliseconds(25))
            }
            environment.textBridge.reassertSelection()
        }
    }

    private var isListening: Bool {
        if case .listening = environment.wheel.phase { return true }
        return false
    }

    private func run(_ item: WheelItem) {
        guard let action = session?.actions.first(where: { $0.id == item.id }) else { return }
        start(action)
    }

    /// Setup first if the action has unanswered questions, then listen or run.
    private func start(_ action: Action) {
        guard let session else { return }
        let pending = action.pendingSetup
        if !pending.isEmpty, case .aiText(let ai) = action.kind {
            self.session?.settingUp = action
            environment.wheel.update(
                .setup(
                    WheelSetup(
                        name: action.name, symbol: action.symbol, tint: action.tint, questions: pending,
                        answers: ai.parameters
                    )))
            return
        }
        if action.listens(hasSelection: session.hasText) {
            listen(for: action)
        } else {
            execute(action, dictation: nil)
        }
    }

    private func finishSetup(_ answers: [String: String]) {
        guard var action = session?.settingUp else { return }
        session?.settingUp = nil
        action.applySetup(answers)
        environment.configuration.update { configuration in
            if let index = configuration.actions.firstIndex(where: { $0.id == action.id }) {
                configuration.actions[index].applySetup(answers)
            }
        }
        if let index = session?.actions.firstIndex(where: { $0.id == action.id }) {
            session?.actions[index] = action
        }
        Log.actions.notice("Set up action \(action.id, privacy: .public)")
        start(action)
    }

    /// Listen until the user is done, then run the action on the transcript.
    private func listen(for action: Action) {
        var listening = WheelListening(name: action.name, symbol: action.symbol, tint: action.tint)
        environment.wheel.update(.listening(listening))
        var language: String?
        if case .aiText(let ai) = action.kind { language = ai.parameters[SetupQuestion.speechLanguage.rawValue] }
        let updates = environment.voice.start(languageIdentifier: language)

        running?.cancel()
        running = Task { [weak self] in
            do {
                for try await update in updates {
                    guard let self, self.isListening else { return }
                    switch update {
                    case .preparing:
                        listening.isPreparing = true
                    case .listening(let transcript, let level):
                        listening.isPreparing = false
                        listening.transcript = transcript
                        listening.level = level
                    }
                    self.environment.wheel.update(.listening(listening))
                }
                try Task.checkCancellation()
                guard let self else { return }
                let transcript = listening.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !transcript.isEmpty else {
                    self.environment.wheel.flash(
                        symbol: "mic.slash", text: String(localized: "I didn't hear anything."))
                    return
                }
                self.execute(action, dictation: transcript)
            } catch is CancellationError {
                return
            } catch {
                self?.fail(error)
            }
        }
    }

    private func execute(_ action: Action, dictation: String?) {
        guard let session else { return }
        let input = ActionInput(
            selection: session.selection, dictation: dictation, context: session.context, profile: session.profile
        )
        let engine = environment.makeEngine()
        environment.wheel.update(.working(title: action.name, text: ""))

        running?.cancel()
        running = Task { [weak self] in
            do {
                for try await update in engine.run(action, input: input) {
                    self?.handle(update, action: action)
                }
            } catch is CancellationError {
                return
            } catch {
                self?.fail(error)
            }
        }
    }

    private func handle(_ update: ActionUpdate, action: Action) {
        switch update {
        case .progress(let text):
            environment.wheel.update(.working(title: action.name, text: text))
        case .finished(let text, let output):
            session?.result = text
            guard let text else {
                environment.wheel.dismiss()
                return
            }
            switch output {
            case .replace where session?.selection != nil || !action.requiresSelection:
                apply(.replace)
            case .copy:
                apply(.copy)
            default:
                environment.wheel.update(.result(title: action.name, text: text, canReplace: true))
            }
        }
    }

    private func apply(_ command: ResultCommand) {
        guard let session, let text = session.result else { return }
        let bridge = environment.textBridge
        switch command {
        case .copy:
            bridge.copy(text)
            environment.wheel.flash(symbol: "doc.on.doc", text: String(localized: "Copied"))
        case .replace:
            environment.wheel.dismiss()
            Task {
                do {
                    try await bridge.replaceSelection(with: text, in: session.context)
                } catch {
                    bridge.copy(text)
                    Log.text.error("Replace failed; copied instead: \(error.localizedDescription, privacy: .public)")
                }
            }
        }
        self.session = nil
    }

    private func fail(_ error: Error) {
        if case SpokesError.microphoneDenied = error {
            environment.permissions.openMicrophoneSettings()
        }
        switch error {
        case SpokesError.aiNotSetUp, SpokesError.aiKeyRejected:
            environment.wheel.dismiss()
            windows.showSettings(.ai)
            return
        default:
            break
        }
        let message = (error as? LocalizedError)?.errorDescription ?? String(localized: "Something went wrong.")
        environment.wheel.update(.message(symbol: "exclamationmark.triangle", text: message))
    }

    private func cancel() {
        environment.voice.cancel()
        running?.cancel()
        running = nil
        session = nil
    }

    // MARK: - Observation

    private func observeTriggerSettings() {
        withObservationTracking {
            _ = environment.configuration.configuration.triggers
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                self.environment.triggers.apply(self.environment.configuration.configuration.triggers)
                self.observeTriggerSettings()
            }
        }
    }
}

/// What one opening of the wheel knows.
private struct WheelSession {
    let context: AppContext
    let selection: TextSelection?
    let profile: Profile
    var actions: [Action]
    /// The action whose setup questions are on the wheel.
    var settingUp: Action?
    var result: String?

    var hasText: Bool { !(selection?.text.isEmpty ?? true) }
}
