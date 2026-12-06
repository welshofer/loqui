import SwiftUI

struct ReaderListView: View {
    @Environment(ContentStore.self) private var content

    var body: some View {
        List {
            Section {
                Text("Real Latin and graded stories. Tap any word to look it up, tap a line to hear it.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(1...4, id: \.self) { level in
                let items = content.readings.filter { $0.level == level }
                if !items.isEmpty {
                    Section(levelName(level)) {
                        ForEach(items) { r in
                            NavigationLink(value: r) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(r.title).font(.headline)
                                    LatinText(r.latin, font: .subheadline).foregroundStyle(.secondary)
                                    if let source = r.source {
                                        Text(source).font(.caption).foregroundStyle(.tertiary)
                                    }
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Reader")
    }

    private func levelName(_ level: Int) -> String {
        switch level {
        case 1: "Beginner"
        case 2: "Elementary"
        case 3: "Intermediate"
        default: "Real Roman texts"
        }
    }
}

private struct LookupToken: Identifiable {
    let text: String
    let id = UUID()
}

struct ReaderTextView: View {
    let reading: Reading
    @Environment(Speaker.self) private var speaker
    @State private var showTranslation = false
    @State private var lookup: LookupToken?
    @State private var practiceLine: Sentence?
    @AppStorage(SettingsKey.pronunciation) private var pronunciation = LatinPronunciation.ecclesiastical.rawValue

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(reading.title).font(.largeTitle.bold())
                    LatinText(reading.latin, font: .title3).foregroundStyle(.secondary)
                    if let source = reading.source {
                        Text(source).font(.subheadline).foregroundStyle(.tertiary)
                    }
                }
                Text(reading.intro).foregroundStyle(.secondary)
                if reading.suggestEcclesiastical == true && pronunciation != LatinPronunciation.ecclesiastical.rawValue {
                    Button {
                        pronunciation = LatinPronunciation.ecclesiastical.rawValue
                    } label: {
                        Label("This text is traditionally read in Church Latin. Switch pronunciation?", systemImage: "building.columns")
                            .font(.footnote)
                    }
                    .buttonStyle(.bordered)
                }

                HStack(spacing: 12) {
                    Button {
                        if speaker.sequenceIndex != nil { speaker.stop() } else { speaker.speakSequence(reading.lines.map(\.la)) }
                    } label: {
                        Label(speaker.sequenceIndex != nil ? "Stop" : "Read aloud",
                              systemImage: speaker.sequenceIndex != nil ? "stop.fill" : "play.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    Toggle(isOn: $showTranslation.animation()) {
                        Text("English")
                    }
                    .toggleStyle(.button)
                    .buttonStyle(.bordered)
                }

                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(reading.lines.enumerated()), id: \.offset) { i, line in
                        lineView(i, line)
                        if i < reading.lines.count - 1 { Divider() }
                    }
                }
                .card(padding: 14)

                if !reading.glossary.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Glossary").font(.title3.bold())
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(reading.glossary) { g in
                                HStack(alignment: .firstTextBaseline) {
                                    LatinText(g.la, font: .body.weight(.semibold))
                                    Text("— \(g.en)").foregroundStyle(.secondary)
                                }
                            }
                        }
                        .card()
                    }
                }
            }
            .padding()
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { speaker.stop() }
        .sheet(item: $lookup) { t in
            LookupSheet(token: t.text, glossary: reading.glossary)
        }
        .sheet(item: $practiceLine) { s in
            SpeakPracticeSheet(latin: s.la, english: s.en)
        }
    }

    private func lineView(_ i: Int, _ line: Sentence) -> some View {
        let active = speaker.sequenceIndex == i || speaker.isSpeaking(line.la)
        return HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 6) {
                FlowLayout(spacing: 6, lineSpacing: 4) {
                    ForEach(Array(line.la.split(separator: " ").enumerated()), id: \.offset) { _, token in
                        Button { lookup = LookupToken(text: String(token)) } label: {
                            LatinText(String(token), font: .title3)
                                .foregroundStyle(active ? Color.accentColor : .primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                if showTranslation {
                    Text(line.en).font(.callout).foregroundStyle(.secondary)
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Menu {
                Button("Play", systemImage: "speaker.wave.2") { speaker.speak(line.la) }
                Button("Play slowly", systemImage: "tortoise") { speaker.speak(line.la, slow: true) }
                Button("Practice saying it", systemImage: "mic") { practiceLine = line }
            } label: {
                Image(systemName: active ? "speaker.wave.3.fill" : "ellipsis.circle")
                    .font(.system(size: 18))
                    .frame(width: 34, height: 34)
            } primaryAction: {
                speaker.toggle(line.la)
            }
        }
        .padding(.vertical, 10)
        .background(active ? Color.accentColor.opacity(0.06) : .clear)
    }
}
