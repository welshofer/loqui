import AVFoundation
import Observation
import Speech

/// Listens to the learner through the microphone and transcribes what they say.
///
/// There is no Latin speech model, so this uses the Italian recognizer, primed with
/// the words being practiced. The transcript is then compared by sound, not spelling.
@Observable
final class SpeechListener {
    enum State: Equatable {
        case idle
        case listening
        case finished
        case denied(String)
        case unavailable(String)
    }

    private(set) var state: State = .idle
    private(set) var transcript = ""

    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private var silenceTimer: Task<Void, Never>?
    @ObservationIgnored private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "it-IT"))

    var isListening: Bool { state == .listening }

    func start(hints: [String]) async {
        reset()
        guard let recognizer, recognizer.isAvailable else {
            state = .unavailable("Speech recognition isn’t available right now. Check your connection, or download Italian dictation in Settings › General › Keyboard.")
            return
        }
        guard await Self.requestSpeechAuthorization() == .authorized else {
            state = .denied("Speech recognition is turned off for Loqui. You can turn it on in Settings › Privacy & Security › Speech Recognition.")
            return
        }
        guard await AVAudioApplication.requestRecordPermission() else {
            state = .denied("Microphone access is turned off for Loqui. You can turn it on in Settings › Privacy & Security › Microphone.")
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let req = SFSpeechAudioBufferRecognitionRequest()
            req.shouldReportPartialResults = true
            req.contextualStrings = hints.map(LatinPhonetics.stripMacrons)
            req.taskHint = .dictation
            req.addsPunctuation = false
            // Keep the learner's voice on the device whenever the device can do it.
            if recognizer.supportsOnDeviceRecognition { req.requiresOnDeviceRecognition = true }
            request = req

            guard Self.installTap(on: engine.inputNode, request: req) else {
                state = .unavailable("No microphone input was found on this device.")
                cleanUpAudio()
                return
            }
            engine.prepare()
            try engine.start()

            task = Self.startRecognition(recognizer: recognizer, request: req) { [weak self] text, done in
                Task { @MainActor in self?.handle(text: text, done: done) }
            }
            state = .listening
            armSilenceTimer(seconds: 6)
        } catch {
            state = .unavailable("Couldn’t start listening: \(error.localizedDescription)")
            cleanUpAudio()
        }
    }

    /// Stop recording; the final transcript arrives shortly after.
    func stop() {
        guard state == .listening else { return }
        silenceTimer?.cancel()
        cleanUpAudio()
        request?.endAudio()
        // If the recognizer never answers, finish anyway.
        silenceTimer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            self?.finish()
        }
    }

    func reset() {
        silenceTimer?.cancel()
        task?.cancel()
        task = nil
        cleanUpAudio()
        request = nil
        transcript = ""
        state = .idle
    }

    private func handle(text: String?, done: Bool) {
        if let text, !text.isEmpty { transcript = text }
        if done {
            finish()
        } else if state == .listening, !transcript.isEmpty {
            armSilenceTimer(seconds: 1.4)   // stop once the speaker pauses
        }
    }

    private func finish() {
        silenceTimer?.cancel()
        cleanUpAudio()
        task?.cancel()
        task = nil
        request = nil
        if state == .listening || state == .idle { state = .finished }
        Speaker.usePlaybackSession()
    }

    private func armSilenceTimer(seconds: Double) {
        silenceTimer?.cancel()
        silenceTimer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            self?.stop()
        }
    }

    private func cleanUpAudio() {
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
    }

    // These run their callbacks on background queues, so they are kept off the main actor.

    nonisolated private static func installTap(on node: AVAudioInputNode, request: SFSpeechAudioBufferRecognitionRequest) -> Bool {
        let format = node.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { return false }
        node.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
        return true
    }

    nonisolated private static func startRecognition(
        recognizer: SFSpeechRecognizer,
        request: SFSpeechAudioBufferRecognitionRequest,
        onUpdate: @escaping @Sendable (String?, Bool) -> Void
    ) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            let text = result?.bestTranscription.formattedString
            let done = (result?.isFinal ?? false) || error != nil
            onUpdate(text, done)
        }
    }

    nonisolated private static func requestSpeechAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
    }
}
