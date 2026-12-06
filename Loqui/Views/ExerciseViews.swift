import SwiftUI

struct ExerciseView: View {
    let exercise: Exercise
    @Binding var response: ExerciseResponse
    let checked: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text(exercise.instruction)
                .font(.title3.weight(.bold))
            switch exercise.kind {
            case let .choice(prompt, promptLatin, options, optionsLatin, answer, audio):
                ChoiceExercise(prompt: prompt, promptLatin: promptLatin, options: options, optionsLatin: optionsLatin,
                               answer: answer, audio: audio, response: $response, checked: checked)
            case let .listen(audio, options, answer):
                ListenExercise(audio: audio, options: options, answer: answer, response: $response, checked: checked)
            case let .build(latin, tiles, _):
                BuildExercise(latin: latin, tiles: tiles, response: $response, checked: checked)
            case let .type(prompt, _, _):
                TypeExercise(prompt: prompt, response: $response, checked: checked)
            case let .speak(latin, english):
                SpeakPracticePanel(latin: latin, english: english) { score in
                    response = .spoken(score)
                }
                .disabled(checked)
            }
        }
    }
}

struct OptionButton: View {
    enum Status { case normal, selected, correct, wrong }
    let text: String
    let latin: Bool
    let status: Status
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Group {
                    if latin { LatinText(text, font: .title3) } else { Text(text).font(.body) }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                switch status {
                case .correct: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                case .wrong: Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
                default: EmptyView()
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(border, lineWidth: 2))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var border: Color {
        switch status {
        case .normal: Color.primary.opacity(0.08)
        case .selected: .accentColor
        case .correct: .green
        case .wrong: .red
        }
    }

    private var background: Color {
        switch status {
        case .normal: Color(.secondarySystemGroupedBackground)
        case .selected: Color.accentColor.opacity(0.1)
        case .correct: Color.green.opacity(0.12)
        case .wrong: Color.red.opacity(0.1)
        }
    }
}

private func optionStatus(_ i: Int, answer: Int, response: ExerciseResponse, checked: Bool) -> OptionButton.Status {
    let selected = response == .choice(i)
    if checked {
        if i == answer { return .correct }
        if selected { return .wrong }
        return .normal
    }
    return selected ? .selected : .normal
}

struct ChoiceExercise: View {
    let prompt: String
    let promptLatin: Bool
    let options: [String]
    let optionsLatin: Bool
    let answer: Int
    let audio: String?
    @Binding var response: ExerciseResponse
    let checked: Bool
    @Environment(Speaker.self) private var speaker
    @AppStorage(SettingsKey.autoplay) private var autoplay = true

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 10) {
                if promptLatin {
                    LatinText(prompt, font: .title.weight(.semibold))
                } else {
                    Text(prompt).font(.title2.weight(.semibold))
                }
                Spacer(minLength: 0)
                if let audio { SpeakButton(text: audio, size: 20, prominent: true) }
            }
            .card()
            VStack(spacing: 10) {
                ForEach(options.indices, id: \.self) { i in
                    OptionButton(text: options[i], latin: optionsLatin,
                                 status: optionStatus(i, answer: answer, response: response, checked: checked)) {
                        guard !checked else { return }
                        response = .choice(i)
                        if optionsLatin { speaker.speak(options[i]) }
                    }
                }
            }
        }
        .task {
            if autoplay, let audio { speaker.speak(audio) }
        }
    }
}

struct ListenExercise: View {
    let audio: String
    let options: [String]
    let answer: Int
    @Binding var response: ExerciseResponse
    let checked: Bool
    @Environment(Speaker.self) private var speaker

    var body: some View {
        VStack(spacing: 22) {
            HStack(spacing: 24) {
                Button { speaker.speak(audio) } label: {
                    Image(systemName: "speaker.wave.3.fill")
                        .font(.system(size: 38, weight: .semibold))
                        .symbolEffect(.variableColor.iterative, isActive: speaker.isSpeaking(audio))
                        .foregroundStyle(.white)
                        .frame(width: 104, height: 104)
                        .background(Color.accentColor.gradient, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Play again")
                Button { speaker.speak(audio, slow: true) } label: {
                    Image(systemName: "tortoise.fill")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                        .frame(width: 60, height: 60)
                        .background(Color.accentColor.opacity(0.12), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Play slowly")
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)

            if checked {
                LatinText(audio, font: .title2.weight(.semibold))
            }

            VStack(spacing: 10) {
                ForEach(options.indices, id: \.self) { i in
                    OptionButton(text: options[i], latin: false,
                                 status: optionStatus(i, answer: answer, response: response, checked: checked)) {
                        guard !checked else { return }
                        response = .choice(i)
                    }
                }
            }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(300))
            speaker.speak(audio)
        }
    }
}

struct BuildExercise: View {
    let latin: String
    let tiles: [String]
    @Binding var response: ExerciseResponse
    let checked: Bool
    @State private var chosen: [Int] = []
    @Environment(Speaker.self) private var speaker

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .center) {
                LatinText(latin, font: .title2.weight(.semibold))
                Spacer(minLength: 0)
                SpeakButton(text: latin, size: 20, prominent: true)
            }
            .card()

            FlowLayout(spacing: 8, lineSpacing: 10) {
                ForEach(chosen, id: \.self) { i in
                    tile(tiles[i]) {
                        guard !checked else { return }
                        chosen.removeAll { $0 == i }
                    }
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                    .foregroundStyle(.tertiary)
            )
            .overlay {
                if chosen.isEmpty {
                    Text("Tap the words in order").font(.subheadline).foregroundStyle(.tertiary)
                }
            }

            FlowLayout(spacing: 8, lineSpacing: 10) {
                ForEach(tiles.indices, id: \.self) { i in
                    let used = chosen.contains(i)
                    tile(tiles[i]) {
                        guard !checked, !used else { return }
                        chosen.append(i)
                    }
                    .opacity(used ? 0.25 : 1)
                    .disabled(used)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .animation(.snappy(duration: 0.2), value: chosen)
        .onChange(of: chosen) { _, new in
            response = new.isEmpty ? .none : .tiles(new.map { tiles[$0] })
        }
        .task {
            try? await Task.sleep(for: .milliseconds(300))
            if UserDefaults.standard.bool(forKey: SettingsKey.autoplay) { speaker.speak(latin) }
        }
    }

    private func tile(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .font(.body.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.primary.opacity(0.12)))
                .shadow(color: .black.opacity(0.06), radius: 0, y: 2)
        }
        .buttonStyle(.plain)
    }
}

struct TypeExercise: View {
    let prompt: String
    @Binding var response: ExerciseResponse
    let checked: Bool
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(prompt).font(.title2.weight(.semibold)).card()
            TextField("Latin", text: $text)
                .font(.title2)
                .fontDesign(.serif)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focused)
                .padding(14)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
                .disabled(checked)
                .onChange(of: text) { _, new in
                    let t = new.trimmingCharacters(in: .whitespaces)
                    response = t.isEmpty ? .none : .text(t)
                }
            Text("Macrons (ā, ē…) are optional.").font(.footnote).foregroundStyle(.secondary)
        }
        .onAppear { focused = true }
    }
}
