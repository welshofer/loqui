import SwiftUI

struct HomeView: View {
    @Binding var selection: AppTab
    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress
    @AppStorage(SettingsKey.dailyGoal) private var dailyGoal = 30
    @State private var practicePhrase: Phrase?
    @State private var activeLesson: Lesson?

    private var greeting: (la: String, en: String) {
        let hour = Calendar.current.component(.hour, from: .now)
        switch hour {
        case 5..<12: return (SpeechCorpus.greetings[0], "Hello! Good morning.")
        case 12..<18: return (SpeechCorpus.greetings[1], "Hello! How are you?")
        default: return (SpeechCorpus.greetings[2], "Hello! Good evening.")
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 16, alignment: .top)], spacing: 16) {
                    continueCard
                    reviewCard
                    phraseCard
                    wordCard
                    weekCard
                    speakCard
                }
            }
            .padding()
            .frame(maxWidth: 1000)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Hodiē")
        .sheet(item: $practicePhrase) { phrase in
            SpeakPracticeSheet(latin: phrase.la, english: phrase.en)
        }
        .fullScreenCover(item: $activeLesson) { lesson in
            LessonSessionView(lesson: lesson)
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    LatinText(greeting.la, font: .title2.weight(.semibold))
                    SpeakButton(text: greeting.la, size: 15)
                }
                Text(greeting.en).foregroundStyle(.secondary)
            }
            Spacer()
            ZStack {
                Circle().stroke(Color.accentColor.opacity(0.15), lineWidth: 8)
                Circle()
                    .trim(from: 0, to: min(1, Double(progress.todayXP) / Double(max(1, dailyGoal))))
                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text("\(progress.streak)").font(.title3.bold()).monospacedDigit()
                    Image(systemName: "flame.fill").font(.caption).foregroundStyle(.orange)
                }
            }
            .frame(width: 66, height: 66)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(progress.streak) day streak, \(progress.todayXP) of \(dailyGoal) points today")
        }
        .card()
    }

    @ViewBuilder private var continueCard: some View {
        if let lesson = progress.nextLesson(in: content.lessons) {
            VStack(alignment: .leading, spacing: 12) {
                Label(progress.data.lessonScores.isEmpty ? "Start here" : "Continue", systemImage: "play.circle.fill")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Color.accentColor)
                HStack(spacing: 14) {
                    BadgeIcon(symbol: lesson.symbol, size: 52)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Lesson \(lesson.id)").font(.caption).foregroundStyle(.secondary)
                        Text(lesson.title).font(.headline)
                        LatinText(lesson.latin, font: .subheadline).foregroundStyle(.secondary)
                    }
                }
                Text(lesson.summary).font(.subheadline).foregroundStyle(.secondary).lineLimit(3)
                HStack {
                    NavigationLink(value: lesson) {
                        Text("Read lesson").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    Button { activeLesson = lesson } label: {
                        Text("Practice").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }
                .controlSize(.large)
            }
            .card()
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Label("Course complete", systemImage: "laurel.leading")
                    .font(.headline).foregroundStyle(Color.accentColor)
                Text("Optimē! You’ve finished every lesson. Keep your vocabulary fresh with daily review, and try the Reader.")
                    .foregroundStyle(.secondary)
            }
            .card()
        }
    }

    private var reviewCard: some View {
        let due = progress.dueCardIDs().count
        let total = progress.data.cards.count
        return Button { selection = .review } label: {
            HStack(spacing: 14) {
                BadgeIcon(symbol: "rectangle.stack.fill", color: due > 0 ? .orange : .green, size: 52)
                VStack(alignment: .leading, spacing: 3) {
                    Text(due > 0 ? "\(due) word\(due == 1 ? "" : "s") to review" : "Review is up to date")
                        .font(.headline).foregroundStyle(.primary)
                    Text(total == 0 ? "Finish a lesson to add words to your review deck."
                                    : "\(total) words in your deck · \(progress.matureCount) well known")
                        .font(.subheadline).foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
            .card()
        }
        .buttonStyle(.plain)
    }

    private var phraseCard: some View {
        let phrase = content.phraseOfTheDay
        return VStack(alignment: .leading, spacing: 10) {
            Text("Phrase of the day").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            HStack(alignment: .top) {
                LatinText(phrase.la, font: .title3.weight(.semibold))
                Spacer()
                SpeakButton(text: phrase.la, size: 18, prominent: true)
            }
            Text(phrase.en).foregroundStyle(.secondary)
            if let note = phrase.note {
                Text(note).font(.footnote).foregroundStyle(.tertiary)
            }
            Button { practicePhrase = phrase } label: {
                Label("Say it", systemImage: "mic.fill")
            }
            .buttonStyle(.bordered)
        }
        .card()
    }

    private var wordCard: some View {
        let word = content.wordOfTheDay
        return NavigationLink(value: word) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Word of the day").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                HStack(alignment: .top) {
                    LatinText(word.la, font: .title.weight(.semibold)).foregroundStyle(.primary)
                    Spacer()
                    SpeakButton(text: word.bareHeadword, size: 18, prominent: true)
                }
                LatinText(word.dictionaryForm, font: .subheadline).foregroundStyle(.secondary)
                Text(word.en).foregroundStyle(.primary)
                Text("See all forms ›").font(.footnote).foregroundStyle(Color.accentColor)
            }
            .card()
        }
        .buttonStyle(.plain)
    }

    private var weekCard: some View {
        let days = (0..<7).reversed().map { progress.xp(onDaysAgo: $0) }
        let peak = max(days.max() ?? 1, dailyGoal, 1)
        let symbols = Calendar.current.veryShortWeekdaySymbols
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("This week").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
                Text("\(progress.data.xp) XP total").font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
            }
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(Array(days.enumerated()), id: \.offset) { i, xp in
                    let date = Calendar.current.date(byAdding: .day, value: i - 6, to: .now) ?? .now
                    VStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 5)
                            .fill(xp >= dailyGoal ? Color.accentColor : Color.accentColor.opacity(xp > 0 ? 0.45 : 0.12))
                            .frame(height: max(6, 70 * CGFloat(xp) / CGFloat(peak)))
                        Text(symbols[Calendar.current.component(.weekday, from: date) - 1])
                            .font(.caption2).foregroundStyle(i == 6 ? .primary : .secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 92, alignment: .bottom)
        }
        .card()
    }

    private var speakCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Quick speaking practice").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            Text("Hear a phrase, say it back, and get feedback on your pronunciation.")
                .foregroundStyle(.secondary)
            Button {
                practicePhrase = content.phrases.randomElement()
            } label: {
                Label("Loquāmur! Let’s talk", systemImage: "waveform")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .card()
    }
}
