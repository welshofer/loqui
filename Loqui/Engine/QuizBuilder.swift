import Foundation

struct Exercise: Identifiable {
    enum Kind {
        /// Pick the right option. `audio` is spoken when shown.
        case choice(prompt: String, promptLatin: Bool, options: [String], optionsLatin: Bool, answer: Int, audio: String?)
        /// Hear Latin, pick its meaning.
        case listen(audio: String, options: [String], answer: Int)
        /// Read and hear a Latin sentence, then build its English translation from tiles.
        case build(latin: String, tiles: [String], solution: [String])
        /// Type the Latin for an English word.
        case type(prompt: String, answer: String, alternatives: [String])
        /// Say a Latin phrase aloud.
        case speak(latin: String, english: String)
    }

    let id = UUID()
    let kind: Kind
    let instruction: String
    /// Latin shown (and spoken) in the feedback banner.
    var feedbackLatin: String?
    var note: String?
    var isRetry = false

    func retry() -> Exercise {
        var copy = Exercise(kind: kind, instruction: instruction, feedbackLatin: feedbackLatin, note: note)
        copy.isRetry = true
        return copy
    }

    var correctAnswer: String {
        switch kind {
        case let .choice(_, _, options, _, answer, _): options[answer]
        case let .listen(_, options, answer): options[answer]
        case let .build(_, _, solution): solution.joined(separator: " ")
        case let .type(_, answer, _): answer
        case let .speak(latin, _): latin
        }
    }

    var answerIsLatin: Bool {
        switch kind {
        case let .choice(_, _, _, optionsLatin, _, _): optionsLatin
        case .type, .speak: true
        default: false
        }
    }

    var isSpeaking: Bool {
        if case .speak = kind { return true }
        return false
    }

    func isCorrect(_ response: ExerciseResponse) -> Bool {
        switch (kind, response) {
        case let (.choice(_, _, _, _, answer, _), .choice(i)): i == answer
        case let (.listen(_, _, answer), .choice(i)): i == answer
        case let (.build(_, _, solution), .tiles(t)):
            QuizBuilder.normalizeEnglish(t.joined(separator: " ")) == QuizBuilder.normalizeEnglish(solution.joined(separator: " "))
        case let (.type(_, answer, alternatives), .text(s)):
            ([answer] + alternatives).contains { LatinPhonetics.key($0) == LatinPhonetics.key(s.trimmingCharacters(in: .whitespacesAndNewlines)) }
        case let (.speak, .spoken(score)): score >= 0.5
        case (.speak, .skipped): true
        default: false
        }
    }
}

enum ExerciseResponse: Equatable {
    case none
    case choice(Int)
    case tiles([String])
    case text(String)
    case spoken(Double)
    case skipped
}

enum QuizBuilder {
    static func normalizeEnglish(_ s: String) -> String {
        s.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "'’")).inverted)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    /// Pick `count` distinct distractors that don't collide with the answer.
    static func distractors(for answer: String, from candidates: [String], count: Int = 3) -> [String] {
        var seen: Set<String> = [LatinPhonetics.key(answer)]
        var out: [String] = []
        for c in candidates.shuffled() {
            let k = LatinPhonetics.key(c)
            if seen.contains(k) { continue }
            seen.insert(k)
            out.append(c)
            if out.count == count { break }
        }
        return out
    }

    static func choice(answer: String, distractors: [String]) -> (options: [String], index: Int) {
        let options = ([answer] + distractors).shuffled()
        return (options, options.firstIndex(of: answer) ?? 0)
    }

    // MARK: Lesson session

    static func exercises(for lesson: Lesson, content: ContentStore) -> [Exercise] {
        let lessonWords = content.words(in: lesson.id).shuffled()
        let pool = content.words(through: lesson.id)
        let earlierSentences = content.lessons.filter { $0.id <= lesson.id }.flatMap(\.sentences)

        var vocab: [Exercise] = []
        for (i, w) in lessonWords.prefix(6).enumerated() {
            vocab.append(i.isMultiple(of: 2) ? latinToEnglish(w, pool: pool, all: content.words)
                                             : englishToLatin(w, pool: pool, all: content.words))
        }
        for w in lessonWords.dropFirst(6).prefix(2) {
            vocab.append(listenWord(w, pool: pool, all: content.words))
        }
        if let w = lessonWords.first(where: { [.noun, .verb, .adj].contains($0.pos) && !$0.bareHeadword.contains(" ") }) {
            vocab.append(typeWord(w))
        }

        var drills: [Exercise] = []
        for spec in lesson.drills ?? [] {
            for _ in 0..<2 {
                if let d = drill(spec, pool: pool, content: content) { drills.append(d) }
            }
        }

        let sentences = lesson.sentences.shuffled()
        var sentenceEx: [Exercise] = []
        let buildable = sentences.filter { normalizeEnglish($0.en).split(separator: " ").count >= 3 }
        for s in buildable.prefix(2) {
            sentenceEx.append(build(s, others: earlierSentences))
        }
        for s in sentences.filter({ !buildable.prefix(2).contains($0) }).prefix(2) {
            sentenceEx.append(translateSentence(s, others: earlierSentences))
        }
        if let s = sentences.last {
            sentenceEx.append(listenSentence(s, others: earlierSentences))
        }

        var all = (vocab + drills.prefix(4) + sentenceEx).shuffled()
        // Finish by speaking: one short sentence and one word.
        if let s = lesson.sentences.min(by: { $0.la.count < $1.la.count }) {
            all.append(Exercise(kind: .speak(latin: s.la, english: s.en), instruction: "Say this aloud"))
        }
        if let w = lessonWords.first(where: { $0.pos != .phrase }) ?? lessonWords.first {
            all.insert(Exercise(kind: .speak(latin: w.bareHeadword, english: w.en), instruction: "Say this word aloud"),
                       at: min(all.count, all.count / 2))
        }
        return all
    }

    static func latinToEnglish(_ w: Word, pool: [Word], all: [Word]) -> Exercise {
        let same = pool.filter { $0.pos == w.pos && $0.id != w.id }.map(\.en)
        let wrong = distractors(for: w.en, from: same.count >= 3 ? same : all.map(\.en))
        let (options, index) = choice(answer: w.en, distractors: wrong)
        return Exercise(kind: .choice(prompt: w.la, promptLatin: true, options: options, optionsLatin: false, answer: index, audio: w.la),
                        instruction: "What does this mean?", feedbackLatin: w.la, note: w.dictionaryForm)
    }

    static func englishToLatin(_ w: Word, pool: [Word], all: [Word]) -> Exercise {
        let same = pool.filter { $0.pos == w.pos && $0.id != w.id }.map(\.la)
        let wrong = distractors(for: w.la, from: same.count >= 3 ? same : all.map(\.la))
        let (options, index) = choice(answer: w.la, distractors: wrong)
        return Exercise(kind: .choice(prompt: w.en, promptLatin: false, options: options, optionsLatin: true, answer: index, audio: nil),
                        instruction: "Choose the Latin", feedbackLatin: w.la, note: w.dictionaryForm)
    }

    static func listenWord(_ w: Word, pool: [Word], all: [Word]) -> Exercise {
        let same = pool.filter { $0.pos == w.pos && $0.id != w.id }.map(\.en)
        let wrong = distractors(for: w.en, from: same.count >= 3 ? same : all.map(\.en))
        let (options, index) = choice(answer: w.en, distractors: wrong)
        return Exercise(kind: .listen(audio: w.la, options: options, answer: index),
                        instruction: "Listen. What does it mean?", feedbackLatin: w.la)
    }

    static func typeWord(_ w: Word) -> Exercise {
        let alternatives = w.la.components(separatedBy: ", ").map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "!?. ")) }
        return Exercise(kind: .type(prompt: w.en, answer: w.bareHeadword, alternatives: alternatives),
                        instruction: "Type the Latin (macrons optional)", feedbackLatin: w.bareHeadword, note: w.dictionaryForm)
    }

    static func translateSentence(_ s: Sentence, others: [Sentence]) -> Exercise {
        let wrong = distractors(for: s.en, from: others.filter { $0 != s }.map(\.en))
        let (options, index) = choice(answer: s.en, distractors: wrong)
        return Exercise(kind: .choice(prompt: s.la, promptLatin: true, options: options, optionsLatin: false, answer: index, audio: s.la),
                        instruction: "Translate", feedbackLatin: s.la)
    }

    static func listenSentence(_ s: Sentence, others: [Sentence]) -> Exercise {
        let wrong = distractors(for: s.en, from: others.filter { $0 != s }.map(\.en))
        let (options, index) = choice(answer: s.en, distractors: wrong)
        return Exercise(kind: .listen(audio: s.la, options: options, answer: index),
                        instruction: "Listen. What was said?", feedbackLatin: s.la)
    }

    private static let properNames: Set<String> = ["I", "Marcus", "Julia", "Caesar", "Rome", "Italy", "Sicily", "Gauls", "Roman", "Latin"]

    static func tokens(_ english: String) -> [String] {
        english.components(separatedBy: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "'’")).inverted)
            .filter { !$0.isEmpty }
            .enumerated()
            .map { i, t in (i == 0 && !properNames.contains(t)) ? t.lowercased() : t }
    }

    static func build(_ s: Sentence, others: [Sentence]) -> Exercise {
        let solution = tokens(s.en)
        let used = Set(solution.map { $0.lowercased() })
        let spare = Array(Set(others.filter { $0 != s }.flatMap { tokens($0.en) }.filter { !used.contains($0.lowercased()) }))
        let tiles = (solution + spare.shuffled().prefix(3)).shuffled()
        return Exercise(kind: .build(latin: s.la, tiles: tiles, solution: solution),
                        instruction: "Translate into English", feedbackLatin: s.la)
    }

    // MARK: Grammar drills

    static func drill(_ spec: DrillSpec, pool: [Word], content: ContentStore) -> Exercise? {
        switch spec.type {
        case "noun": nounDrill(spec, pool: pool, content: content)
        case "verb": verbDrill(spec, pool: pool, content: content)
        case "adj": adjectiveDrill(spec, pool: pool, content: content)
        default: nil
        }
    }

    private static func candidates(_ spec: DrillSpec, pool: [Word], content: ContentStore, pos: PartOfSpeech, filter: (Word) -> Bool) -> [Word] {
        if let ids = spec.words { return ids.compactMap { content.wordsByID[$0] } }
        return pool.filter { $0.pos == pos && filter($0) }
    }

    static func nounDrill(_ spec: DrillSpec, pool: [Word], content: ContentStore) -> Exercise? {
        let words = candidates(spec, pool: pool, content: content, pos: .noun) { w in
            spec.decl.map { $0.contains(Morphology.declension(of: w) ?? 0) } ?? true
        }
        guard let w = words.randomElement(), let t = Morphology.decline(w) else { return nil }
        let cases = (spec.cases?.compactMap(GramCase.init(rawValue:)) ?? [.nom, .gen, .dat, .acc, .abl])
        guard let c = cases.randomElement(), let n = GramNumber.allCases.randomElement() else { return nil }
        let answer = t.form(c, n)
        let wrong = distractors(for: answer, from: t.allForms)
        guard wrong.count >= 2 else { return nil }
        let (options, index) = choice(answer: answer, distractors: wrong)
        return Exercise(kind: .choice(prompt: "\(c.name) \(n.name.lowercased()) of \(w.la)", promptLatin: false,
                                      options: options, optionsLatin: true, answer: index, audio: nil),
                        instruction: "Choose the form", feedbackLatin: answer, note: "\(w.dictionaryForm) — \(w.en)")
    }

    static func verbDrill(_ spec: DrillSpec, pool: [Word], content: ContentStore) -> Exercise? {
        let words = candidates(spec, pool: pool, content: content, pos: .verb) { w in
            guard let c = Morphology.conjugation(of: w) else { return false }
            return spec.conj.map { $0.contains(c.rawValue) } ?? true
        }
        guard let w = words.randomElement(), let v = Morphology.conjugate(w) else { return nil }
        let tenses = (spec.tenses?.compactMap(Tense.init(rawValue:)) ?? [.present]).filter { v.tenses[$0] != nil }
        guard let tense = tenses.randomElement() else { return nil }
        let person = Int.random(in: 0..<6)
        let answer = v.form(tense, person: person)
        var pool = v.tenses[tense] ?? []
        for t in Set(tenses + [.present]) where t != tense { pool.append(v.form(t, person: person)) }
        let wrong = distractors(for: answer, from: pool)
        guard wrong.count >= 2 else { return nil }
        let (options, index) = choice(answer: answer, distractors: wrong)
        return Exercise(kind: .choice(prompt: "\(w.pp?.first ?? w.la) → \(personPronouns[person]), \(tense.name.lowercased())", promptLatin: false,
                                      options: options, optionsLatin: true, answer: index, audio: nil),
                        instruction: "Conjugate", feedbackLatin: answer, note: "\(w.dictionaryForm) — \(w.en)")
    }

    static func adjectiveDrill(_ spec: DrillSpec, pool: [Word], content: ContentStore) -> Exercise? {
        let adjectives = candidates(spec, pool: pool, content: content, pos: .adj) { _ in true }
        let nouns = pool.filter { $0.pos == .noun && ["m", "f", "n"].contains($0.g ?? "") && Morphology.decline($0) != nil }
        guard let a = adjectives.randomElement(), let table = Morphology.declineAdjective(a),
              let noun = nouns.randomElement(), let nounTable = Morphology.decline(noun),
              let gender = Gender(rawValue: noun.g ?? "") else { return nil }
        let cases = (spec.cases?.compactMap(GramCase.init(rawValue:)) ?? [.nom, .acc])
        guard let c = cases.randomElement(), let n = GramNumber.allCases.randomElement() else { return nil }
        let answer = table.table(for: gender).form(c, n)
        var others = Gender.allCases.map { table.table(for: $0).form(c, n) }
        others += table.table(for: gender).allForms
        let wrong = distractors(for: answer, from: others)
        guard wrong.count >= 2 else { return nil }
        let (options, index) = choice(answer: answer, distractors: wrong)
        let nounForm = nounTable.form(c, n)
        return Exercise(kind: .choice(prompt: "\(nounForm) ___  (\(a.forms?.first ?? a.la): \(gender.name.lowercased()) \(c.name.lowercased()) \(n.name.lowercased()))",
                                      promptLatin: false, options: options, optionsLatin: true, answer: index, audio: nil),
                        instruction: "Make the adjective agree", feedbackLatin: "\(nounForm) \(answer)",
                        note: "\(noun.la) = \(noun.en); \(a.dictionaryForm) = \(a.en)")
    }
}
