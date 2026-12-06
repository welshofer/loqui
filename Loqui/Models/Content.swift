import Foundation
import Observation

enum PartOfSpeech: String, Codable, CaseIterable, Hashable {
    case noun, verb, adj, adv, prep, conj, pron, num, interj, phrase

    var label: String {
        switch self {
        case .noun: "Noun"
        case .verb: "Verb"
        case .adj: "Adjective"
        case .adv: "Adverb"
        case .prep: "Preposition"
        case .conj: "Conjunction"
        case .pron: "Pronoun"
        case .num: "Number"
        case .interj: "Interjection"
        case .phrase: "Phrase"
        }
    }
}

struct Word: Codable, Identifiable, Hashable {
    let id: String
    let la: String
    let en: String
    let pos: PartOfSpeech
    let lesson: Int
    var gen: String?
    var g: String?
    var i: Bool?
    var pp: [String]?
    var forms: [String]?
    var ovr: [String: String]?
    var note: String?

    var dictionaryForm: String {
        switch pos {
        case .noun:
            if let gen { return "\(la), \(gen)" + (g.map { " \($0)." } ?? "") }
        case .verb:
            if let pp { return pp.joined(separator: ", ") }
        case .adj:
            if let forms { return forms.joined(separator: ", ") }
        default:
            break
        }
        return la
    }

    /// The headword without punctuation, as you'd type it.
    var bareHeadword: String {
        la.components(separatedBy: ",").first!
            .trimmingCharacters(in: CharacterSet(charactersIn: "!?.-– ").union(.whitespaces))
    }

    var grammarSummary: String {
        switch pos {
        case .noun:
            let d = Morphology.declension(of: self).map { "\(ordinal($0)) declension" } ?? "noun"
            let gender = switch g {
            case "m": "masculine"
            case "f": "feminine"
            case "n": "neuter"
            case "m/f": "masculine or feminine"
            default: ""
            }
            return [d, gender, i == true ? "i-stem" : ""].filter { !$0.isEmpty }.joined(separator: " · ")
        case .verb:
            let c = Morphology.conjugation(of: self)?.name ?? "verb"
            return id == "loquor" ? "deponent · 3rd conjugation" : c
        case .adj:
            if let f = forms, f.count == 3, f[1].hasSuffix("a") { return "1st/2nd declension adjective" }
            return "3rd declension adjective"
        default:
            return pos.label.lowercased()
        }
    }
}

func ordinal(_ n: Int) -> String {
    switch n {
    case 1: "1st"
    case 2: "2nd"
    case 3: "3rd"
    default: "\(n)th"
    }
}

struct TableSpec: Codable, Hashable {
    let kind: String          // noun, adj, verb, pronoun, custom, endings
    var word: String?
    var tenses: [String]?
    var title: String?
    var columns: [String]?
    var rows: [[String]]?
}

struct LessonSection: Codable, Hashable {
    let heading: String
    let body: String
    var tables: [TableSpec]?
}

struct Sentence: Codable, Hashable, Identifiable {
    let la: String
    let en: String
    var id: String { la }
}

struct DrillSpec: Codable, Hashable {
    let type: String          // noun, verb, adj
    var decl: [Int]?
    var cases: [String]?
    var conj: [String]?
    var tenses: [String]?
    var words: [String]?
}

struct Lesson: Codable, Identifiable, Hashable {
    let id: Int
    let title: String
    let latin: String
    let summary: String
    let symbol: String
    let sections: [LessonSection]
    let sentences: [Sentence]
    var drills: [DrillSpec]?
}

struct Phrase: Codable, Identifiable, Hashable {
    let cat: String
    let la: String
    let en: String
    var note: String?
    var id: String { la }
}

struct Gloss: Codable, Hashable, Identifiable {
    let la: String
    let en: String
    var forms: [String]?
    var id: String { la }
}

struct Reading: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let latin: String
    let level: Int
    let intro: String
    var source: String?
    var suggestEcclesiastical: Bool?
    let lines: [Sentence]
    let glossary: [Gloss]
}

@Observable
final class ContentStore {
    let words: [Word]
    let lessons: [Lesson]
    let phrases: [Phrase]
    let readings: [Reading]
    let wordsByID: [String: Word]
    @ObservationIgnored private let formIndex: [String: [FormHit]]

    init() {
        words = Self.load("vocab")
        lessons = Self.load("lessons")
        phrases = Self.load("phrases")
        readings = Self.load("readings")
        wordsByID = Dictionary(words.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })

        var index: [String: [String: (form: String, parses: [String])]] = [:]
        for w in words {
            for (form, parse) in Morphology.analyses(of: w) where !form.isEmpty && form != "—" {
                let k = LatinPhonetics.key(form)
                var entry = index[k, default: [:]][w.id] ?? (form, [])
                if !entry.parses.contains(parse) { entry.parses.append(parse) }
                index[k, default: [:]][w.id] = entry
            }
        }
        formIndex = index.mapValues { byWord in
            byWord.map { FormHit(wordID: $0.key, form: $0.value.form, parses: $0.value.parses) }
                .sorted { $0.wordID < $1.wordID }
        }
    }

    static func load<T: Decodable>(_ name: String) -> T {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
            fatalError("Missing \(name).json in bundle")
        }
        do {
            return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
        } catch {
            fatalError("Could not decode \(name).json: \(error)")
        }
    }

    func words(in lesson: Int) -> [Word] { words.filter { $0.lesson == lesson } }
    func words(through lesson: Int) -> [Word] { words.filter { $0.lesson <= lesson } }
    func lesson(_ id: Int) -> Lesson? { lessons.first { $0.id == id } }

    /// Find the dictionary entries a written form could belong to.
    func lookup(_ token: String) -> [FormHit] {
        let k = LatinPhonetics.key(token.trimmingCharacters(in: .punctuationCharacters.union(.whitespaces).union(.symbols)))
        guard !k.isEmpty else { return [] }
        if let hits = formIndex[k] { return hits }
        for enclitic in ["que", "ne", "ve"] where k.hasSuffix(enclitic) && k.count > enclitic.count + 1 {
            if let hits = formIndex[String(k.dropLast(enclitic.count))] {
                return hits.map { FormHit(wordID: $0.wordID, form: $0.form, parses: $0.parses.map { "\($0) + -\(enclitic)" }) }
            }
        }
        return []
    }

    func search(_ query: String) -> [Word] {
        let q = LatinPhonetics.key(query.trimmingCharacters(in: .whitespaces))
        guard !q.isEmpty else { return words }
        return words.filter {
            LatinPhonetics.key($0.la).contains(q) || $0.en.localizedCaseInsensitiveContains(query)
                || LatinPhonetics.key($0.dictionaryForm).contains(q)
        }
    }

    // Deterministic "of the day" picks
    private var dayNumber: Int {
        Int(Date.now.timeIntervalSince1970 / 86_400)
    }
    var phraseOfTheDay: Phrase { phrases[dayNumber % phrases.count] }
    var wordOfTheDay: Word {
        let interesting = words.filter { [.noun, .verb, .adj].contains($0.pos) }
        return interesting[(dayNumber * 7) % interesting.count]
    }
}
