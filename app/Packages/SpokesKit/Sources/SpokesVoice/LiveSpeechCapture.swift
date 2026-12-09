@preconcurrency import AVFoundation
import Speech
import SpokesCore

/// Dictation with the Mac's own speech model (SpeechAnalyzer): the microphone feeds an
/// on-device transcriber, so audio never leaves the Mac. Only the final transcript goes on,
/// to the AI action the user picked.
@MainActor
public final class LiveSpeechCapture: SpeechCapturing {
    private var session: Session?

    public init() {}

    public func start(languageIdentifier: String?) -> AsyncThrowingStream<SpeechUpdate, Error> {
        cancel()
        let (stream, continuation) = AsyncThrowingStream<SpeechUpdate, Error>.makeStream()
        let session = Session(continuation: continuation)
        self.session = session
        session.task = Task { [weak self] in
            do {
                try await session.run(languageIdentifier: languageIdentifier)
                continuation.finish()
            } catch is CancellationError {
                continuation.finish()
            } catch {
                Log.voice.error("Dictation failed: \(error.localizedDescription, privacy: .public)")
                continuation.finish(throwing: error)
            }
            if self?.session === session { self?.session = nil }
        }
        continuation.onTermination = { _ in
            Task { @MainActor in session.stopAudio() }
        }
        return stream
    }

    public func finish() {
        session?.finishInput()
    }

    public func cancel() {
        guard let session else { return }
        self.session = nil
        session.task?.cancel()
        session.stopAudio()
    }
}

/// One dictation: the audio engine, the analyzer and the transcript so far.
@MainActor
private final class Session {
    let continuation: AsyncThrowingStream<SpeechUpdate, Error>.Continuation
    var task: Task<Void, Never>?
    private let engine = AVAudioEngine()
    private var input: AsyncStream<AnalyzerInput>.Continuation?
    private var analyzer: SpeechAnalyzer?
    private var level: Float = 0
    private var finalized = ""
    private var volatile = ""

    init(continuation: AsyncThrowingStream<SpeechUpdate, Error>.Continuation) {
        self.continuation = continuation
    }

    func run(languageIdentifier: String?) async throws {
        continuation.yield(.preparing)
        guard await Self.microphoneAllowed() else { throw SpokesError.microphoneDenied }

        let wanted = languageIdentifier.map(Locale.init(identifier:)) ?? .current
        guard SpeechTranscriber.isAvailable,
            let locale = await SpeechTranscriber.supportedLocale(equivalentTo: wanted)
        else { throw SpokesError.speechUnavailable }

        let transcriber = SpeechTranscriber(locale: locale, preset: .progressiveTranscription)
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            Log.voice.notice("Downloading the speech model for \(locale.identifier, privacy: .public)")
            try await request.downloadAndInstall()
        }
        try Task.checkCancellation()

        let microphoneFormat = engine.inputNode.outputFormat(forBus: 0)
        guard microphoneFormat.sampleRate > 0, microphoneFormat.channelCount > 0 else {
            throw SpokesError.microphoneDenied
        }
        let analyzerFormat =
            await SpeechAnalyzer.bestAvailableAudioFormat(
                compatibleWith: [transcriber], considering: microphoneFormat) ?? microphoneFormat

        let analyzer = SpeechAnalyzer(modules: [transcriber])
        let (inputSequence, input) = AsyncStream<AnalyzerInput>.makeStream()
        self.analyzer = analyzer
        self.input = input
        try await analyzer.start(inputSequence: inputSequence)

        let feeder = AudioFeeder(from: microphoneFormat, to: analyzerFormat, input: input) { [weak self] level in
            Task { @MainActor in self?.updateLevel(level) }
        }
        engine.inputNode.installTap(onBus: 0, bufferSize: 2048, format: microphoneFormat, block: feeder.tapBlock)
        engine.prepare()
        try engine.start()
        Log.voice.notice("Listening (\(locale.identifier, privacy: .public))")
        publish()

        try await withTaskCancellationHandler {
            for try await result in transcriber.results {
                let text = String(result.text.characters)
                if result.isFinal {
                    finalized += text
                    volatile = ""
                } else {
                    volatile = text
                }
                publish()
            }
        } onCancel: {
            Task { await analyzer.cancelAndFinishNow() }
        }
    }

    /// The user is done: stop the microphone and let the analyzer finish what it heard. The
    /// results end once it has, which ends `run`.
    func finishInput() {
        stopAudio()
        guard let analyzer else {
            task?.cancel()
            return
        }
        Task {
            do {
                try await analyzer.finalizeAndFinishThroughEndOfInput()
            } catch {
                Log.voice.error("Could not finish the transcript: \(error.localizedDescription, privacy: .public)")
                await analyzer.cancelAndFinishNow()
            }
        }
    }

    func stopAudio() {
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        input?.finish()
        input = nil
    }

    private func updateLevel(_ newLevel: Float) {
        level = newLevel
        publish()
    }

    private func publish() {
        let transcript = (finalized + volatile).trimmingCharacters(in: .whitespacesAndNewlines)
        continuation.yield(.listening(transcript: transcript, level: level))
    }

    private static func microphoneAllowed() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: true
        case .notDetermined: await AVCaptureDevice.requestAccess(for: .audio)
        default: false
        }
    }
}

/// Converts microphone buffers to the analyzer's format on the audio thread.
// @unchecked Sendable: the converter is only touched from the tap block, which Core Audio
// calls serially on its own thread; everything else is immutable.
private final class AudioFeeder: @unchecked Sendable {
    private let converter: AVAudioConverter?
    private let format: AVAudioFormat
    private let input: AsyncStream<AnalyzerInput>.Continuation
    private let onLevel: @Sendable (Float) -> Void
    private var lastLevelReport = ContinuousClock.now

    init(
        from source: AVAudioFormat, to target: AVAudioFormat, input: AsyncStream<AnalyzerInput>.Continuation,
        onLevel: @escaping @Sendable (Float) -> Void
    ) {
        converter = source == target ? nil : AVAudioConverter(from: source, to: target)
        format = target
        self.input = input
        self.onLevel = onLevel
    }

    var tapBlock: AVAudioNodeTapBlock {
        { [self] buffer, _ in feed(buffer) }
    }

    private func feed(_ buffer: AVAudioPCMBuffer) {
        reportLevel(of: buffer)
        guard let converted = convert(buffer) else { return }
        input.yield(AnalyzerInput(buffer: converted))
    }

    private func convert(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        guard let converter else { return buffer }
        let ratio = format.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount((Double(buffer.frameLength) * ratio).rounded(.up)) + 1
        guard let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return nil }
        let source = OneShotBuffer(buffer)
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { _, inputStatus in
            guard let next = source.take() else {
                inputStatus.pointee = .noDataNow
                return nil
            }
            inputStatus.pointee = .haveData
            return next
        }
        return status == .error ? nil : output
    }

    /// The input level, 0...1, about 20 times a second, for the listening indicator.
    private func reportLevel(of buffer: AVAudioPCMBuffer) {
        let now = ContinuousClock.now
        guard now - lastLevelReport > .milliseconds(50), let samples = buffer.floatChannelData?[0] else { return }
        lastLevelReport = now
        let count = Int(buffer.frameLength)
        guard count > 0 else { return }
        var sum: Float = 0
        for index in 0..<count { sum += samples[index] * samples[index] }
        let rms = (sum / Float(count)).squareRoot()
        // About -50 dB is silence, -10 dB is loud speech.
        let decibels = 20 * log10(max(rms, 0.000_01))
        onLevel(min(max((decibels + 50) / 40, 0), 1))
    }
}

/// Hands the converter one buffer, once.
// @unchecked Sendable: `convert(to:error:withInputFrom:)` calls its input block synchronously,
// on the calling thread, so the buffer is never shared.
private final class OneShotBuffer: @unchecked Sendable {
    private var buffer: AVAudioPCMBuffer?

    init(_ buffer: AVAudioPCMBuffer) {
        self.buffer = buffer
    }

    func take() -> AVAudioPCMBuffer? {
        defer { buffer = nil }
        return buffer
    }
}
