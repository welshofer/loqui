import SwiftUI

struct PhrasesView: View {
    @Environment(ContentStore.self) private var content
    @Environment(Speaker.self) private var speaker
    @State private var query = ""
    @State private var practice: Phrase?

    var body: some View {
        let filtered = content.phrases.filter {
            query.isEmpty || LatinPhonetics.key($0.la).contains(LatinPhonetics.key(query)) || $0.en.localizedCaseInsensitiveContains(query)
        }
        let categories = filtered.reduce(into: [String]()) { if !$0.contains($1.cat) { $0.append($1.cat) } }
        List {
            ForEach(categories, id: \.self) { cat in
                Section {
                    ForEach(filtered.filter { $0.cat == cat }) { phrase in
                        PhraseRow(phrase: phrase) { practice = phrase }
                    }
                } header: {
                    HStack {
                        Text(cat)
                        Spacer()
                        Button {
                            speaker.speakSequence(filtered.filter { $0.cat == cat }.map(\.la))
                        } label: {
                            Label("Play all", systemImage: "play.circle").labelStyle(.iconOnly)
                        }
                    }
                }
            }
        }
        .searchable(text: $query, prompt: "Search phrases")
        .navigationTitle("Phrases")
        .sheet(item: $practice) { p in
            SpeakPracticeSheet(latin: p.la, english: p.en)
        }
    }
}

struct PhraseRow: View {
    let phrase: Phrase
    let onPractice: () -> Void
    @Environment(Speaker.self) private var speaker

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                LatinText(phrase.la, font: .body.weight(.semibold))
                    .foregroundStyle(speaker.isSpeaking(phrase.la) ? Color.accentColor : .primary)
                Text(phrase.en).font(.subheadline).foregroundStyle(.secondary)
                if let note = phrase.note {
                    Text(note).font(.caption).foregroundStyle(.tertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture { speaker.toggle(phrase.la) }
            SpeakButton(text: phrase.la, size: 15)
            Button(action: onPractice) {
                Image(systemName: "mic.fill").font(.system(size: 15)).frame(width: 30, height: 30)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Practice saying it")
        }
        .padding(.vertical, 2)
    }
}
