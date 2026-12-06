import SwiftUI

struct DictionaryView: View {
    enum Filter: String, CaseIterable, Identifiable {
        case all = "All", nouns = "Nouns", verbs = "Verbs", adjectives = "Adjectives", other = "Other"
        var id: String { rawValue }

        func matches(_ w: Word) -> Bool {
            switch self {
            case .all: true
            case .nouns: w.pos == .noun
            case .verbs: w.pos == .verb
            case .adjectives: w.pos == .adj
            case .other: ![.noun, .verb, .adj].contains(w.pos)
            }
        }
    }

    @Environment(ContentStore.self) private var content
    @State private var query = ""
    @State private var filter: Filter = .all

    var body: some View {
        let results = content.search(query)
            .filter(filter.matches)
            .sorted { LatinPhonetics.key($0.la) < LatinPhonetics.key($1.la) }
        let formHits = query.count >= 2 ? content.lookup(query) : []

        List {
            Section {
                Picker("Show", selection: $filter) {
                    ForEach(Filter.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
            if !formHits.isEmpty {
                Section("“\(query)” is a form of") {
                    ForEach(formHits) { hit in
                        if let w = content.wordsByID[hit.wordID] {
                            NavigationLink(value: w) {
                                VStack(alignment: .leading, spacing: 3) {
                                    LatinText(w.dictionaryForm, font: .body.weight(.semibold))
                                    Text(w.en).font(.subheadline).foregroundStyle(.secondary)
                                    Text(hit.parses.joined(separator: " · ")).font(.caption).foregroundStyle(Color.accentColor)
                                }
                            }
                        }
                    }
                }
            }
            Section(query.isEmpty ? "\(results.count) words" : "Matches") {
                ForEach(results) { w in
                    NavigationLink(value: w) { WordRow(word: w) }
                }
            }
        }
        .searchable(text: $query, prompt: "Latin or English, any form")
        .navigationTitle("Dictionary")
        .overlay {
            if results.isEmpty && formHits.isEmpty && !query.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
    }
}

struct WordDetailView: View {
    let word: Word
    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress
    @State private var practicing = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 6) {
                            LatinText(word.la, font: .system(size: 38, weight: .semibold))
                            LatinText(word.dictionaryForm, font: .title3).foregroundStyle(.secondary)
                        }
                        Spacer()
                        VStack(spacing: 2) {
                            SpeakButton(text: word.bareHeadword, size: 22, prominent: true)
                            SpeakButton(text: word.bareHeadword, slow: true, size: 16)
                        }
                    }
                    Text(word.en).font(.title3)
                    HStack(spacing: 8) {
                        tag(word.grammarSummary)
                        if let lesson = content.lesson(word.lesson) {
                            NavigationLink(value: lesson) { tag("Lesson \(lesson.id)", highlighted: true) }
                        }
                    }
                    if let note = word.note {
                        Text(note).font(.callout).foregroundStyle(.secondary)
                    }
                    HStack(spacing: 10) {
                        Button {
                            progress.isInReview(word.id) ? progress.removeFromReview(word.id) : progress.addToReview(word.id)
                        } label: {
                            Label(progress.isInReview(word.id) ? "In review deck" : "Add to review",
                                  systemImage: progress.isInReview(word.id) ? "checkmark.circle.fill" : "plus.circle")
                        }
                        .buttonStyle(.bordered)
                        Button { practicing = true } label: {
                            Label("Say it", systemImage: "mic.fill")
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(.top, 4)
                }
                .card()

                let tables = TableFactory.tables(for: word)
                if !tables.isEmpty {
                    Text("All forms").font(.title3.bold())
                    Text("Tap any form to hear it.").font(.footnote).foregroundStyle(.secondary).padding(.top, -14)
                    ForEach(tables) { FormTableView(table: $0) }
                }
            }
            .padding()
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(word.bareHeadword)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $practicing) {
            SpeakPracticeSheet(latin: word.bareHeadword, english: word.en)
        }
    }

    private func tag(_ text: String, highlighted: Bool = false) -> some View {
        Text(text)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background((highlighted ? Color.accentColor : Color.secondary).opacity(0.12), in: Capsule())
            .foregroundStyle(highlighted ? Color.accentColor : .secondary)
    }
}

/// Shown when a word is tapped in the Reader.
struct LookupSheet: View {
    let token: String
    var glossary: [Gloss] = []
    @Environment(ContentStore.self) private var content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let clean = token.trimmingCharacters(in: .punctuationCharacters.union(.symbols).union(.whitespaces))
        let hits = content.lookup(clean)
        let glosses = glossary.filter { g in
            let k = LatinPhonetics.key(clean)
            return LatinPhonetics.key(g.la.components(separatedBy: ",").first ?? "") == k
                || (g.forms ?? []).contains { LatinPhonetics.key($0) == k }
        }
        NavigationStack {
            List {
                Section {
                    HStack {
                        LatinText(clean, font: .largeTitle.weight(.semibold))
                        Spacer()
                        SpeakButton(text: clean, size: 22, prominent: true)
                    }
                    .listRowBackground(Color.clear)
                }
                ForEach(glosses) { g in
                    Section("From this text’s glossary") {
                        VStack(alignment: .leading, spacing: 4) {
                            LatinText(g.la, font: .headline)
                            Text(g.en).foregroundStyle(.secondary)
                        }
                    }
                }
                if !hits.isEmpty {
                    Section("Dictionary") {
                        ForEach(hits) { hit in
                            if let w = content.wordsByID[hit.wordID] {
                                NavigationLink {
                                    WordDetailView(word: w)
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        LatinText(w.dictionaryForm, font: .headline)
                                        Text(w.en).foregroundStyle(.secondary)
                                        Text(hit.parses.joined(separator: " · ")).font(.caption).foregroundStyle(Color.accentColor)
                                    }
                                }
                            }
                        }
                    }
                }
                if hits.isEmpty && glosses.isEmpty {
                    Text("This word isn’t in Loqui’s dictionary yet.").foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Look up")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
