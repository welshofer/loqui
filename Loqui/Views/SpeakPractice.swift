import SwiftUI

/// Hear a phrase, say it back, and see how close you were.
struct SpeakPracticePanel: View {
    let latin: String
    var english: String?
    var onResult: (Double) -> Void = { _ in }

    @State private var listener = SpeechListener()
    @State private var result: LatinPhonetics.SpeechScore?
    @Environment(Speaker.self) private var speaker
    @Environment(ProgressStore.self) private var progress
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 10) {
                LatinText(latin, font: .title.weight(.semibold))
                    .multilineTextAlignment(.center)
                if let english {
                    Text(english).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                HStack(spacing: 4) {
                    SpeakButton(text: latin, size: 18, prominent: true)
                    SpeakButton(text: latin, slow: true, size: 18, prominent: true)
                }
            }
            .frame(maxWidth: .infinity)
            .card()

            micButton

            statusArea
        }
        .onChange(of: listener.state) { _, state in
            if state == .finished { evaluate() }
        }
        .onDisappear { listener.reset() }
        #if DEBUG
        // Screenshots: `-DemoHeard "..."` shows a score as if that had been heard.
        .task {
            if let heard = UserDefaults.standard.string(forKey: "DemoHeard") {
                result = LatinPhonetics.score(target: latin, heard: heard)
            }
        }
        #endif
    }

    private var micButton: some View {
        Button {
            if listener.isListening {
                listener.stop()
            } else {
                result = nil
                speaker.stop()
                Task { await listener.start(hints: LatinPhonetics.words(latin)) }
            }
        } label: {
            ZStack {
                if listener.isListening {
                    Circle()
                        .fill(Color.red.opacity(0.18))
                        .frame(width: 130, height: 130)
                        .phaseAnimator([0.85, 1.1]) { view, scale in
                            view.scaleEffect(scale)
                        } animation: { _ in .easeInOut(duration: 0.7) }
                }
                Image(systemName: listener.isListening ? "stop.fill" : "mic.fill")
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 96, height: 96)
                    .background((listener.isListening ? Color.red : Color.accentColor).gradient, in: Circle())
            }
            .frame(width: 130, height: 130)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(listener.isListening ? "Stop listening" : "Start speaking")
    }

    @ViewBuilder private var statusArea: some View {
        switch listener.state {
        case .idle:
            Text(result == nil ? "Tap the microphone and say the phrase." : "Tap to try again.")
                .foregroundStyle(.secondary)
            if let result { ScoreView(score: result) }
        case .listening:
            VStack(spacing: 6) {
                Text("Listening…").font(.headline).foregroundStyle(.red)
                Text(listener.transcript.isEmpty ? " " : "“\(listener.transcript)”")
                    .foregroundStyle(.secondary)
            }
        case .finished:
            if let result {
                ScoreView(score: result)
                if !listener.transcript.isEmpty {
                    Text("Heard: “\(listener.transcript)”").font(.footnote).foregroundStyle(.secondary)
                }
            }
        case let .denied(message), let .unavailable(message):
            VStack(spacing: 10) {
                Text(message).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                if case .denied = listener.state {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                }
                Button("I said it aloud") { onResult(0.5); result = .init(overall: 0.5, words: []) }
                    .buttonStyle(.bordered)
            }
        }
    }

    private func evaluate() {
        let s = LatinPhonetics.score(target: latin, heard: listener.transcript)
        result = s
        onResult(s.overall)
        if s.overall >= 0.5 { progress.recordSpoken(xp: 5) }
    }
}

struct ScoreView: View {
    let score: LatinPhonetics.SpeechScore

    private var color: Color {
        score.overall >= 0.75 ? .green : score.overall >= 0.5 ? .orange : .red
    }

    private var verdict: (String, String) {
        switch score.overall {
        case 0.85...: ("Optimē!", "Excellent pronunciation.")
        case 0.7..<0.85: ("Bene!", "Very close.")
        case 0.5..<0.7: ("Satis bene.", "Good enough — listen once more to polish it.")
        default: ("Iterum!", "Again! Listen carefully and try once more.")
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 14) {
                ZStack {
                    Circle().stroke(color.opacity(0.2), lineWidth: 6)
                    Circle().trim(from: 0, to: score.overall).stroke(color, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(Int(score.overall * 100))").font(.headline).monospacedDigit()
                }
                .frame(width: 54, height: 54)
                VStack(alignment: .leading, spacing: 2) {
                    LatinText(verdict.0, font: .headline)
                    Text(verdict.1).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            if !score.words.isEmpty {
                FlowLayout(spacing: 6, lineSpacing: 6) {
                    ForEach(Array(score.words.enumerated()), id: \.offset) { _, item in
                        LatinText(item.word, font: .body.weight(.medium))
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(wordColor(item.score).opacity(0.15), in: Capsule())
                            .foregroundStyle(wordColor(item.score))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .card()
    }

    private func wordColor(_ s: Double) -> Color {
        s >= 0.7 ? .green : s >= 0.45 ? .orange : .red
    }
}

struct SpeakPracticeSheet: View {
    let latin: String
    var english: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    SpeakPracticePanel(latin: latin, english: english)
                    Text("Loqui compares the sounds you make with the Latin. There’s no Latin speech model, so it listens with an Italian one; aim for clear vowels and steady rhythm.")
                        .font(.footnote)
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
                .padding()
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Speak")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .presentationDetents([.large])
    }
}
