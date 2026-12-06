import SwiftUI

struct LessonSessionView: View {
    let lesson: Lesson
    @Environment(\.dismiss) private var dismiss
    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress
    @Environment(Speaker.self) private var speaker
    @AppStorage(SettingsKey.autoplay) private var autoplay = true

    @State private var queue: [Exercise] = []
    @State private var originalCount = 0
    @State private var index = 0
    @State private var response: ExerciseResponse = .none
    @State private var checked = false
    @State private var lastCorrect = false
    @State private var firstTryCorrect = 0
    @State private var finished = false
    @State private var confirmQuit = false
    @State private var feedbackTrigger = 0

    private var current: Exercise? { queue[safe: index] }

    var body: some View {
        NavigationStack {
            Group {
                if finished {
                    SessionSummaryView(lesson: lesson, correct: firstTryCorrect, total: originalCount,
                                       newWords: content.words(in: lesson.id).count) { dismiss() }
                } else if let ex = current {
                    VStack(spacing: 0) {
                        ProgressView(value: Double(index), total: Double(max(1, queue.count)))
                            .tint(.accentColor)
                            .padding(.horizontal)
                            .padding(.top, 8)
                        ScrollView {
                            ExerciseView(exercise: ex, response: $response, checked: checked)
                                .id(ex.id)
                                .padding()
                                .frame(maxWidth: 640)
                                .frame(maxWidth: .infinity)
                        }
                        .scrollDismissesKeyboard(.interactively)
                        footer(ex)
                    }
                } else {
                    ProgressView()
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(lesson.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") {
                        if finished || index == 0 { close() } else { confirmQuit = true }
                    }
                }
            }
            .confirmationDialog("Leave this practice session?", isPresented: $confirmQuit, titleVisibility: .visible) {
                Button("Leave", role: .destructive) { close() }
                Button("Keep going", role: .cancel) {}
            } message: {
                Text("Your progress in this session won’t be saved.")
            }
            .sensoryFeedback(trigger: feedbackTrigger) { _, _ in lastCorrect ? .success : .error }
        }
        .onAppear {
            if queue.isEmpty {
                queue = QuizBuilder.exercises(for: lesson, content: content)
                originalCount = queue.count
                #if DEBUG
                // Screenshots: `-UIExercise build` starts with the first exercise of that kind.
                if let kind = UserDefaults.standard.string(forKey: "UIExercise"),
                   let i = queue.firstIndex(where: { String(describing: $0.kind).hasPrefix(kind) }) {
                    queue.insert(queue.remove(at: i), at: 0)
                }
                #endif
            }
        }
    }

    private func close() {
        speaker.stop()
        dismiss()
    }

    @ViewBuilder
    private func footer(_ ex: Exercise) -> some View {
        VStack(spacing: 12) {
            if checked {
                FeedbackBanner(exercise: ex, correct: lastCorrect, response: response)
            }
            HStack(spacing: 12) {
                if ex.isSpeaking && !checked {
                    Button("Skip") {
                        response = .skipped
                        check(ex)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                }
                Button {
                    checked ? next() : check(ex)
                } label: {
                    Text(checked ? "Continue" : "Check")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(checked ? (lastCorrect ? .green : .accentColor) : .accentColor)
                .controlSize(.large)
                .disabled(!checked && response == .none)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity)
        .background(.bar)
        .animation(.snappy, value: checked)
    }

    private func check(_ ex: Exercise) {
        let ok = ex.isCorrect(response)
        lastCorrect = ok
        checked = true
        feedbackTrigger += 1
        if ok, !ex.isRetry { firstTryCorrect += 1 }
        if !ok { queue.append(ex.retry()) }
        if autoplay, let latin = ex.feedbackLatin, !ex.isSpeaking {
            speaker.speak(latin)
        }
    }

    private func next() {
        speaker.stop()
        response = .none
        checked = false
        if index + 1 < queue.count {
            index += 1
        } else {
            let score = Int((Double(firstTryCorrect) / Double(max(1, originalCount)) * 100).rounded())
            progress.completeLesson(lesson.id, score: score, wordIDs: content.words(in: lesson.id).map(\.id),
                                    xp: 10 * firstTryCorrect + 20)
            withAnimation { finished = true }
        }
    }
}

struct FeedbackBanner: View {
    let exercise: Exercise
    let correct: Bool
    let response: ExerciseResponse

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.title2)
                .foregroundStyle(correct ? .green : .red)
            VStack(alignment: .leading, spacing: 4) {
                Text(headline).font(.headline).foregroundStyle(correct ? .green : .red)
                if !correct || exercise.note != nil {
                    if !correct, !exercise.isSpeaking {
                        if exercise.answerIsLatin {
                            LatinText(exercise.correctAnswer, font: .body.weight(.semibold))
                        } else {
                            Text(exercise.correctAnswer).font(.body.weight(.semibold))
                        }
                    }
                    if let latin = exercise.feedbackLatin, latin != exercise.correctAnswer {
                        LatinText(latin, font: .subheadline).foregroundStyle(.secondary)
                    }
                    if let note = exercise.note {
                        LatinText(note, font: .footnote).foregroundStyle(.secondary)
                    }
                }
            }
            Spacer(minLength: 0)
            if let latin = exercise.feedbackLatin {
                SpeakButton(text: latin, size: 16)
            }
        }
        .padding(12)
        .background((correct ? Color.green : Color.red).opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private var headline: String {
        if case .skipped = response { return "Skipped — try saying it later" }
        if exercise.isSpeaking { return correct ? "Bene dictum! Well said!" : "Not quite — listen and try again" }
        let praise = ["Optimē!", "Rēctē!", "Bene!", "Euge!"]
        return correct ? praise[Int(exercise.id.uuid.0) % praise.count] : "Correct answer:"
    }
}

struct SessionSummaryView: View {
    let lesson: Lesson
    let correct: Int
    let total: Int
    let newWords: Int
    let done: () -> Void

    private var score: Double { Double(correct) / Double(max(1, total)) }

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: score >= 0.8 ? "laurel.leading" : "flag.checkered")
                .font(.system(size: 72))
                .foregroundStyle(Color.accentColor.gradient)
                .symbolEffect(.bounce, value: correct)
            VStack(spacing: 6) {
                LatinText(score >= 0.9 ? "Optimē!" : score >= 0.7 ? "Bene fēcistī!" : "Perge!", font: .largeTitle.weight(.bold))
                Text(score >= 0.9 ? "Excellent!" : score >= 0.7 ? "Well done!" : "Keep going!")
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 16) {
                stat("\(Int(score * 100))%", "accuracy", "target")
                stat("+\(10 * correct + 20)", "XP", "star.fill")
                stat("\(newWords)", "words to review", "rectangle.stack.fill")
            }
            Text("Lesson \(lesson.id) complete. The new words are now in your review deck, and spaced repetition will bring each one back just before you’d forget it.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 440)
            Spacer()
            Button(action: done) {
                Text("Done").font(.headline).frame(maxWidth: 440)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding()
    }

    private func stat(_ value: String, _ label: String, _ symbol: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol).foregroundStyle(Color.accentColor)
            Text(value).font(.title2.bold()).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(width: 104)
        .padding(.vertical, 14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}
