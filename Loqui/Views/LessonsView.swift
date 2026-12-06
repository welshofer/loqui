import SwiftUI

struct LessonsView: View {
    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress

    private let parts: [(title: String, latin: String, range: ClosedRange<Int>)] = [
        ("Foundations", "Prīncipia", 1...5),
        ("Building Sentences", "Sententiae", 6...10),
        ("Verbs in Motion", "Āctiō", 11...14),
        ("Talking Latin", "Colloquium", 15...19),
    ]

    var body: some View {
        List {
            Section {
                let done = content.lessons.filter { progress.isComplete($0.id) }.count
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("\(done) of \(content.lessons.count) lessons complete").font(.subheadline.weight(.medium))
                        Spacer()
                        Text("\(Int(Double(done) / Double(max(1, content.lessons.count)) * 100))%")
                            .font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                    }
                    ProgressView(value: Double(done), total: Double(max(1, content.lessons.count)))
                }
                .padding(.vertical, 4)
            }
            ForEach(parts, id: \.title) { part in
                Section {
                    ForEach(content.lessons.filter { part.range.contains($0.id) }) { lesson in
                        NavigationLink(value: lesson) { LessonRow(lesson: lesson) }
                    }
                } header: {
                    HStack(alignment: .firstTextBaseline) {
                        Text(part.title)
                        Text("·")
                        LatinText(part.latin, font: .footnote)
                    }
                }
            }
        }
        .navigationTitle("Lessons")
    }
}

struct LessonRow: View {
    let lesson: Lesson
    @Environment(ProgressStore.self) private var progress

    var body: some View {
        HStack(spacing: 14) {
            ZStack(alignment: .bottomTrailing) {
                BadgeIcon(symbol: lesson.symbol, color: progress.isComplete(lesson.id) ? .accentColor : .secondary, size: 44)
                if progress.isComplete(lesson.id) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(.white, .green)
                        .offset(x: 5, y: 5)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("\(lesson.id). \(lesson.title)").font(.headline)
                LatinText(lesson.latin, font: .subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if let score = progress.score(for: lesson.id) {
                Text("\(score)%").font(.caption.weight(.semibold)).monospacedDigit()
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Color.green.opacity(0.15), in: Capsule())
            }
        }
        .padding(.vertical, 4)
    }
}

struct LessonDetailView: View {
    let lesson: Lesson
    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress
    @Environment(Speaker.self) private var speaker
    @State private var practicing = false
    @State private var showTranslations = false
    @State private var speakTarget: Sentence?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                ForEach(Array(lesson.sections.enumerated()), id: \.offset) { _, section in
                    VStack(alignment: .leading, spacing: 12) {
                        Text(section.heading).font(.title3.weight(.bold))
                        RichText(text: section.body)
                        ForEach(section.tables ?? [], id: \.self) { spec in
                            ForEach(TableFactory.tables(for: spec, content: content)) { FormTableView(table: $0) }
                        }
                    }
                }
                vocabulary
                examples
            }
            .padding()
            .padding(.bottom, 80)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Lesson \(lesson.id)")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            Button { practicing = true } label: {
                Label(progress.isComplete(lesson.id) ? "Practice again" : "Start practice", systemImage: "play.fill")
                    .font(.headline)
                    .frame(maxWidth: 480)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding()
            .frame(maxWidth: .infinity)
            .background(.bar)
        }
        .fullScreenCover(isPresented: $practicing) {
            LessonSessionView(lesson: lesson)
        }
        .sheet(item: $speakTarget) { s in
            SpeakPracticeSheet(latin: s.la, english: s.en)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 16) {
                BadgeIcon(symbol: lesson.symbol, size: 64)
                VStack(alignment: .leading, spacing: 4) {
                    Text(lesson.title).font(.largeTitle.weight(.bold))
                    HStack(spacing: 4) {
                        LatinText(lesson.latin, font: .title3).foregroundStyle(.secondary)
                        SpeakButton(text: lesson.latin, size: 14)
                    }
                }
            }
            Text(lesson.summary).foregroundStyle(.secondary)
        }
    }

    private var vocabulary: some View {
        let words = content.words(in: lesson.id)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Vocabulary").font(.title3.weight(.bold))
                Spacer()
                Button {
                    speaker.speakSequence(words.map(\.bareHeadword))
                } label: {
                    Label("Play all", systemImage: "play.circle")
                }
            }
            VStack(spacing: 0) {
                ForEach(words) { w in
                    NavigationLink(value: w) {
                        HStack {
                            WordRow(word: w)
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if w.id != words.last?.id { Divider() }
                }
            }
            .card(padding: 12)
        }
    }

    private var examples: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Example sentences").font(.title3.weight(.bold))
                Spacer()
                Toggle("Translations", isOn: $showTranslations).labelsHidden()
                Text("English").font(.subheadline).foregroundStyle(.secondary)
            }
            VStack(spacing: 0) {
                ForEach(lesson.sentences) { s in
                    HStack(alignment: .top, spacing: 8) {
                        VStack(alignment: .leading, spacing: 4) {
                            LatinText(s.la, font: .title3)
                            if showTranslations {
                                Text(s.en).foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                        .onTapGesture { withAnimation { showTranslations.toggle() } }
                        SpeakButton(text: s.la, size: 16)
                        Button { speakTarget = s } label: {
                            Image(systemName: "mic.fill").font(.system(size: 15)).frame(width: 32, height: 32)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Practice saying this")
                    }
                    .padding(.vertical, 10)
                    if s != lesson.sentences.last { Divider() }
                }
            }
            .card(padding: 14)
        }
    }
}
