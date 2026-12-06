import SwiftUI

struct ReviewView: View {
    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress
    @State private var session: [String]?

    var body: some View {
        Group {
            if let ids = session {
                FlashcardSession(ids: ids) { session = nil }
            } else {
                overview
            }
        }
        .navigationTitle("Review")
        .navigationBarTitleDisplayMode(session == nil ? .large : .inline)
    }

    private var overview: some View {
        let due = progress.dueCardIDs()
        let total = progress.data.cards.count
        return ScrollView {
            VStack(spacing: 20) {
                if total == 0 {
                    EmptyStateView(symbol: "rectangle.stack",
                                   title: "Your deck is empty",
                                   message: "Complete a lesson and its words join your review deck. You can also add any word from the Dictionary.")
                        .padding(.top, 40)
                } else {
                    VStack(spacing: 16) {
                        Image(systemName: due.isEmpty ? "checkmark.seal.fill" : "rectangle.stack.fill")
                            .font(.system(size: 56))
                            .foregroundStyle(due.isEmpty ? Color.green.gradient : Color.accentColor.gradient)
                        if due.isEmpty {
                            Text("All caught up").font(.title2.bold())
                            if let next = progress.nextDueDate {
                                Text("Next review \(next, format: .relative(presentation: .named))")
                                    .foregroundStyle(.secondary)
                            }
                        } else {
                            Text("\(due.count) to review").font(.title2.bold())
                            Text("A few minutes a day keeps your vocabulary strong.").foregroundStyle(.secondary)
                        }
                        Button {
                            session = due.isEmpty
                                ? Array(progress.data.cards.keys.shuffled().prefix(10))
                                : Array(due.prefix(40))
                        } label: {
                            Text(due.isEmpty ? "Extra practice (10 words)" : "Start review")
                                .font(.headline).frame(maxWidth: 360)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                    }
                    .frame(maxWidth: .infinity)
                    .card(padding: 24)

                    HStack(spacing: 12) {
                        stat("\(total)", "in deck")
                        stat("\(progress.data.cards.values.filter { $0.interval > 0 && $0.interval < 21 }.count)", "learning")
                        stat("\(progress.matureCount)", "well known")
                    }

                    Text("How it works: rate each card honestly. “Again” brings it back in minutes; “Good” spaces it out — 1 day, 3 days, then longer and longer.")
                        .font(.footnote).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding()
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.title2.bold()).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .card(padding: 14)
    }
}

struct FlashcardSession: View {
    let ids: [String]
    let onDone: () -> Void

    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress
    @Environment(Speaker.self) private var speaker
    @AppStorage(SettingsKey.autoplay) private var autoplay = true

    @State private var queue: [String] = []
    @State private var index = 0
    @State private var revealed = false
    @State private var latinFirst = true
    @State private var reviewed = 0

    var body: some View {
        VStack(spacing: 16) {
            if let id = queue[safe: index], let word = content.wordsByID[id] {
                HStack {
                    Text("\(reviewed) reviewed").font(.subheadline).foregroundStyle(.secondary)
                    Spacer()
                    Text("\(queue.count - index) left").font(.subheadline).foregroundStyle(.secondary)
                }
                card(word)
                    .onTapGesture { reveal(word) }
                if revealed {
                    gradeButtons(word)
                } else {
                    Button { reveal(word) } label: {
                        Text("Show answer").font(.headline).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.space, modifiers: [])
                }
            } else {
                VStack(spacing: 16) {
                    Spacer()
                    Image(systemName: "laurel.leading").font(.system(size: 60)).foregroundStyle(Color.accentColor.gradient)
                    LatinText("Optimē!", font: .largeTitle.bold())
                    Text("You reviewed \(reviewed) card\(reviewed == 1 ? "" : "s").").foregroundStyle(.secondary)
                    Spacer()
                    Button { onDone() } label: { Text("Done").font(.headline).frame(maxWidth: .infinity) }
                        .buttonStyle(.borderedProminent).controlSize(.large)
                }
            }
        }
        .padding()
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
        .background(Color(.systemGroupedBackground))
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("End", systemImage: "xmark") { speaker.stop(); onDone() }
            }
        }
        .onAppear {
            if queue.isEmpty {
                queue = ids
                prepare()
            }
        }
        .animation(.snappy, value: revealed)
        .animation(.snappy, value: index)
    }

    private func card(_ w: Word) -> some View {
        VStack(spacing: 18) {
            Spacer(minLength: 0)
            if latinFirst || revealed {
                VStack(spacing: 8) {
                    LatinText(w.la, font: .system(size: 40, weight: .semibold))
                        .multilineTextAlignment(.center)
                    if revealed && w.dictionaryForm != w.la {
                        LatinText(w.dictionaryForm, font: .title3).foregroundStyle(.secondary)
                    }
                    SpeakButton(text: w.bareHeadword, size: 22, prominent: true)
                }
            }
            if revealed { Divider().padding(.horizontal, 40) }
            if !latinFirst || revealed {
                Text(w.en).font(latinFirst ? .title2 : .system(size: 32, weight: .semibold))
                    .multilineTextAlignment(.center)
            }
            if revealed {
                Text(w.grammarSummary).font(.footnote).foregroundStyle(.secondary)
                if let note = w.note { Text(note).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center) }
            } else {
                Text(latinFirst ? "What does it mean?" : "How do you say it in Latin?")
                    .font(.subheadline).foregroundStyle(.tertiary)
            }
            Spacer(minLength: 0)
        }
        .padding(24)
        .frame(maxWidth: .infinity, minHeight: 340)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.06), radius: 12, y: 6)
        .id("\(w.id)-\(index)")
        .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
    }

    private func gradeButtons(_ w: Word) -> some View {
        let card = progress.card(w.id) ?? CardState()
        return HStack(spacing: 8) {
            ForEach(Grade.allCases) { g in
                Button { grade(w, g) } label: {
                    VStack(spacing: 2) {
                        Text(g.title).font(.subheadline.weight(.semibold))
                        Text(SRS.intervalLabel(card, g)).font(.caption2).opacity(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(color(g))
                .keyboardShortcut(KeyEquivalent(Character("\(g.rawValue + 1)")), modifiers: [])
            }
        }
        .controlSize(.large)
    }

    private func color(_ g: Grade) -> Color {
        switch g {
        case .again: .red
        case .hard: .orange
        case .good: .green
        case .easy: .blue
        }
    }

    private func reveal(_ w: Word) {
        guard !revealed else { return }
        revealed = true
        if !latinFirst && autoplay { speaker.speak(w.bareHeadword) }
    }

    private func prepare() {
        revealed = false
        latinFirst = Bool.random()
        if latinFirst, autoplay, let id = queue[safe: index], let w = content.wordsByID[id] {
            speaker.speak(w.bareHeadword)
        }
    }

    private func grade(_ w: Word, _ g: Grade) {
        progress.review(w.id, grade: g)
        reviewed += 1
        if g == .again { queue.append(w.id) }   // see it again this session
        index += 1
        prepare()
    }
}
