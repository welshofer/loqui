import AVFoundation
import Observation

enum SettingsKey {
    static let pronunciation = "pronunciation"
    static let speechRate = "speechRate"
    static let voiceID = "voiceID"
    static let markStress = "markStress"
    static let showMacrons = "showMacrons"
    static let autoplay = "autoplay"
    static let dailyGoal = "dailyGoal"

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            pronunciation: LatinPronunciation.ecclesiastical.rawValue,
            speechRate: 0.9,
            markStress: true,
            showMacrons: true,
            autoplay: true,
            dailyGoal: 30,
        ])
    }
}

/// Speaks Latin aloud with an Italian system voice, respelled for Latin pronunciation.
@MainActor
@Observable
final class Speaker: NSObject, AVSpeechSynthesizerDelegate {
    /// The Latin text currently being spoken, if any.
    private(set) var currentText: String?
    /// When playing a sequence, the index of the line being spoken.
    private(set) var sequenceIndex: Int?

    @ObservationIgnored private let synth = AVSpeechSynthesizer()
    @ObservationIgnored private var pending: [ObjectIdentifier: (text: String, index: Int?)] = [:]

    override init() {
        super.init()
        synth.delegate = self
        Self.usePlaybackSession()
    }

    static func usePlaybackSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
    }

    var isSpeaking: Bool { currentText != nil }

    func isSpeaking(_ text: String) -> Bool { currentText == text }

    func speak(_ latin: String, slow: Bool = false) {
        stop()
        enqueue(latin, index: nil, slow: slow)
    }

    func toggle(_ latin: String, slow: Bool = false) {
        if isSpeaking(latin) { stop() } else { speak(latin, slow: slow) }
    }

    func speakSequence(_ lines: [String]) {
        stop()
        for (i, line) in lines.enumerated() { enqueue(line, index: i, slow: false, pause: 0.45) }
    }

    func stop() {
        pending.removeAll()
        if synth.isSpeaking || synth.isPaused { synth.stopSpeaking(at: .immediate) }
        currentText = nil
        sequenceIndex = nil
    }

    private func enqueue(_ latin: String, index: Int?, slow: Bool, pause: TimeInterval = 0) {
        let defaults = UserDefaults.standard
        let style = LatinPronunciation(rawValue: defaults.string(forKey: SettingsKey.pronunciation) ?? "") ?? .ecclesiastical
        let spoken = LatinPhonetics.spokenForm(latin, style: style, markStress: defaults.bool(forKey: SettingsKey.markStress))
        let utterance = AVSpeechUtterance(string: spoken)
        utterance.voice = Self.preferredVoice()
        let rate = defaults.double(forKey: SettingsKey.speechRate)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * Float(rate > 0 ? rate : 0.9) * (slow ? 0.6 : 1)
        utterance.postUtteranceDelay = pause
        pending[ObjectIdentifier(utterance)] = (latin, index)
        Self.usePlaybackSession()
        synth.speak(utterance)
    }

    static var italianVoices: [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix("it") }
            .sorted { a, b in
                a.quality.rawValue != b.quality.rawValue ? a.quality.rawValue > b.quality.rawValue : a.name < b.name
            }
    }

    static func preferredVoice() -> AVSpeechSynthesisVoice? {
        if let id = UserDefaults.standard.string(forKey: SettingsKey.voiceID), !id.isEmpty,
           let v = AVSpeechSynthesisVoice(identifier: id) {
            return v
        }
        return italianVoices.first ?? AVSpeechSynthesisVoice(language: "it-IT")
    }

    // MARK: Delegate (called off the main actor)

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.started(id) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.ended(id) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.ended(id) }
    }

    private func started(_ id: ObjectIdentifier) {
        guard let entry = pending[id] else { return }
        currentText = entry.text
        sequenceIndex = entry.index
    }

    private func ended(_ id: ObjectIdentifier) {
        guard pending.removeValue(forKey: id) != nil else { return }
        if pending.isEmpty {
            currentText = nil
            sequenceIndex = nil
        }
    }
}
