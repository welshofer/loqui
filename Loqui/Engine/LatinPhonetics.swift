import Foundation

enum LatinPronunciation: String, CaseIterable, Identifiable {
    case ecclesiastical, classical   // Church Latin first: it is the default
    var id: String { rawValue }

    var title: String {
        switch self {
        case .classical: "Classical"
        case .ecclesiastical: "Ecclesiastical"
        }
    }

    var detail: String {
        switch self {
        case .classical: "Restored pronunciation of Cicero and Caesar: c and g always hard, v like English w, ae like “eye”. Kaisar, weni widi wiki."
        case .ecclesiastical: "Italianate Church Latin, used in the Vatican and choral music: c before e/i like “ch”, ae like “eh”, v as in English. Cheh-zar, veni vidi vichi."
        }
    }
}

/// Turns written Latin into text an Italian voice will pronounce as Latin, and compares speech.
///
/// iOS ships no Latin voice. Italian is the closest relative, and Italian spelling is phonetic,
/// so respelling Latin in Italian orthography gives a close Latin pronunciation. Stress
/// is computed from vowel length (macrons) and marked with a grave accent so the voice
/// stresses the right syllable.
enum LatinPhonetics {
    static let shortVowels: Set<Character> = ["a", "e", "i", "o", "u", "y"]
    static let longVowels: Set<Character> = ["ā", "ē", "ī", "ō", "ū", "ȳ"]
    private static let macronMap: [Character: Character] = [
        "ā": "a", "ē": "e", "ī": "i", "ō": "o", "ū": "u", "ȳ": "y",
        "Ā": "A", "Ē": "E", "Ī": "I", "Ō": "O", "Ū": "U", "Ȳ": "Y",
    ]
    private static let graves: [Character: Character] = ["a": "à", "e": "è", "i": "ì", "o": "ò", "u": "ù", "y": "ì"]

    static func isVowel(_ c: Character) -> Bool { shortVowels.contains(c) || longVowels.contains(c) }

    static func stripMacrons(_ s: String) -> String {
        String(s.map { macronMap[$0] ?? $0 })
    }

    /// Lowercased, accent-free, for matching and search.
    static func key(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US"))
            .lowercased()
            .replacingOccurrences(of: "j", with: "i")
    }

    // MARK: - Syllables & stress

    struct Nucleus: Equatable {
        var start: Int
        var length: Int
        var long: Bool
    }

    static func nuclei(in w: [Character]) -> [Nucleus] {
        var result: [Nucleus] = []
        var inNucleus = Array(repeating: false, count: w.count)
        var i = 0
        let n = w.count
        while i < n {
            let c = w[i]
            guard isVowel(c) else { i += 1; continue }
            let nextIsVowel = i + 1 < n && isVowel(w[i + 1])
            // consonantal i: iam, Iūlius, eius, cuius
            if c == "i", nextIsVowel, i == 0 || inNucleus[i - 1] {
                i += 1; continue
            }
            // consonantal u: aqua, lingua
            if c == "u", nextIsVowel, i > 0, w[i - 1] == "q" || (w[i - 1] == "g" && i > 1 && w[i - 2] == "n") {
                i += 1; continue
            }
            if i + 1 < n, shortVowels.contains(c) {
                let pair = String([c, w[i + 1]])
                if pair == "ae" || pair == "au" || pair == "oe" {
                    result.append(Nucleus(start: i, length: 2, long: true))
                    inNucleus[i] = true; inNucleus[i + 1] = true
                    i += 2; continue
                }
            }
            result.append(Nucleus(start: i, length: 1, long: longVowels.contains(c)))
            inNucleus[i] = true
            i += 1
        }
        return result
    }

    static func isHeavy(_ w: [Character], _ nucleus: Nucleus, before next: Nucleus) -> Bool {
        if nucleus.long { return true }
        var cons: [Character] = []
        var j = nucleus.start + nucleus.length
        while j < next.start {
            let ch = w[j]
            let isGlideU = ch == "u" && j > 0 && (w[j - 1] == "q" || w[j - 1] == "g")
            if ch != "h" && !isGlideU { cons.append(ch) }
            j += 1
        }
        if cons == ["i"] { return true }                       // eius = ei-ius
        var count = cons.reduce(0) { $0 + ($1 == "x" || $1 == "z" ? 2 : 1) }
        if cons.count == 2, "pbtdcgf".contains(cons[0]), "lr".contains(cons[1]) {
            count = 1                                           // muta cum liquida: te-ne-brae
        }
        return count >= 2
    }

    private static let queWords: Set<String> = [
        "atque", "neque", "itaque", "quoque", "quisque", "quaeque", "quodque", "quidque", "usque", "undique",
        "ubique", "utique", "denique", "plerumque", "quicumque", "quaecumque", "quodcumque", "cuique", "namque",
        "utrumque", "uterque", "absque", "quemque", "quamque",
    ]

    /// Index into `nuclei` of the stressed syllable.
    static func stressIndex(_ w: [Character], _ nu: [Nucleus]) -> Int? {
        let count = nu.count
        guard count >= 2 else { return count == 1 ? 0 : nil }
        let s = stripMacrons(String(w))
        if s.hasSuffix("que"), count >= 3, !queWords.contains(s) {
            return count - 2
        }
        if count == 2 { return 0 }
        return isHeavy(w, nu[count - 2], before: nu[count - 1]) ? count - 2 : count - 3
    }

    /// The stressed syllable's vowel position(s) in a word, for display or tests.
    static func stressedVowel(of word: String) -> String? {
        let w = Array(word.lowercased())
        let nu = nuclei(in: w)
        guard let k = stressIndex(w, nu) else { return nil }
        let n = nu[k]
        return String(w[n.start..<(n.start + n.length)])
    }

    // MARK: - Text for the voice

    static func spokenForm(_ text: String, style: LatinPronunciation, markStress: Bool) -> String {
        var out = ""
        var word = ""
        func flush() {
            if !word.isEmpty { out += speakWord(word, style: style, markStress: markStress); word = "" }
        }
        for ch in text {
            if ch.isLetter { word.append(ch) } else {
                flush()
                // Dashes and quotes read badly; turn them into pauses or drop them.
                switch ch {
                case "—", "–": out += ", "
                case "“", "”", "‘", "’", "\"", "'": break
                default: out.append(ch)
                }
            }
        }
        flush()
        return out
    }

    static func speakWord(_ word: String, style: LatinPronunciation, markStress: Bool) -> String {
        let lower = Array(word.lowercased())
        let nu = nuclei(in: lower)
        let stressed = (markStress && nu.count >= 3) ? stressIndex(lower, nu) : nil
        var starts: [Int: Int] = [:]
        for (k, n) in nu.enumerated() { starts[n.start] = k }

        var out = ""
        var i = 0
        while i < lower.count {
            if let k = starts[i] {
                let n = nu[k]
                var s: String
                if n.length == 2 {
                    let pair = String(lower[i...(i + 1)])
                    switch (pair, style) {
                    case ("ae", .classical): s = "ai"
                    case ("oe", .classical): s = "oi"
                    case ("ae", .ecclesiastical), ("oe", .ecclesiastical): s = "e"
                    default: s = pair
                    }
                } else {
                    let base = macronMap[lower[i]] ?? lower[i]
                    s = String(base == "y" ? "i" : base)
                }
                if k == stressed, let first = s.first, let g = graves[first] {
                    s = String(g) + s.dropFirst()
                }
                out += s
                i += n.length
            } else {
                out.append(macronMap[lower[i]] ?? lower[i])
                i += 1
            }
        }
        return respell(out, style: style)
    }

    private static func isFront(_ c: Character?) -> Bool {
        guard let c else { return false }
        return "eièìé".contains(c)
    }

    static func respell(_ word: String, style: LatinPronunciation) -> String {
        var s = word
            .replacingOccurrences(of: "ph", with: "f")
            .replacingOccurrences(of: "th", with: "t")
            .replacingOccurrences(of: "rh", with: "r")
            .replacingOccurrences(of: "k", with: "c")
            .replacingOccurrences(of: "j", with: "i")
            .replacingOccurrences(of: "y", with: "i")
        switch style {
        case .classical:
            s = s.replacingOccurrences(of: "ch", with: "c")
            let a = Array(s)
            var out = ""
            for (idx, ch) in a.enumerated() {
                let next = idx + 1 < a.count ? a[idx + 1] : nil
                switch ch {
                case "c" where isFront(next): out += "ch"     // Italian “che/chi” = /ke ki/
                case "g" where isFront(next): out += "gh"     // Italian “ghe/ghi” = /ge gi/
                case "v": out += "u"                           // Italian “ue” ≈ /we/
                default: out.append(ch)
                }
            }
            return out
        case .ecclesiastical:
            if s == "mihi" { return "michi" }
            if s == "nihil" { return "nichil" }
            let a = Array(s)
            var out = ""
            for (idx, ch) in a.enumerated() {
                let prev = idx > 0 ? a[idx - 1] : nil
                let next = idx + 1 < a.count ? a[idx + 1] : nil
                let after = idx + 2 < a.count ? a[idx + 2] : nil
                if ch == "t", next == "i", let after, isVowel(LatinPhonetics.plain(after)), idx > 0, !"stx".contains(prev ?? " ") {
                    out += "z"                                 // nātiō → nazio
                } else {
                    out.append(ch)
                }
            }
            return out
        }
    }

    private static func plain(_ c: Character) -> Character {
        let map: [Character: Character] = ["à": "a", "è": "e", "ì": "i", "ò": "o", "ù": "u"]
        return map[c] ?? c
    }

    // MARK: - Comparing speech

    /// A rough sound-alike key, so “vici”, “wiki” and “vīcī” all compare equal.
    static func phoneticKey(_ s: String) -> String {
        var t = key(s).filter { $0.isLetter }
        let pairs: [(String, String)] = [
            ("ph", "f"), ("th", "t"), ("ch", "k"), ("gh", "g"), ("qu", "k"), ("ae", "e"), ("oe", "e"),
            ("c", "k"), ("w", "u"), ("v", "u"), ("y", "i"), ("h", ""), ("z", "s"), ("x", "ks"),
        ]
        for (a, b) in pairs { t = t.replacingOccurrences(of: a, with: b) }
        var out = ""
        for ch in t where out.last != ch { out.append(ch) }
        return out
    }

    static func levenshtein(_ a: [Character], _ b: [Character]) -> Int {
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var prev = Array(0...b.count)
        var cur = Array(repeating: 0, count: b.count + 1)
        for i in 1...a.count {
            cur[0] = i
            for j in 1...b.count {
                cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            swap(&prev, &cur)
        }
        return prev[b.count]
    }

    static func similarity(_ a: String, _ b: String) -> Double {
        let x = Array(phoneticKey(a)), y = Array(phoneticKey(b))
        let m = max(x.count, y.count)
        guard m > 0 else { return 0 }
        return 1 - Double(levenshtein(x, y)) / Double(m)
    }

    static func words(_ s: String) -> [String] {
        s.split(whereSeparator: { !$0.isLetter }).map(String.init)
    }

    struct SpeechScore: Equatable {
        var overall: Double
        var words: [(word: String, score: Double)]

        static func == (l: SpeechScore, r: SpeechScore) -> Bool {
            l.overall == r.overall && l.words.map(\.word) == r.words.map(\.word)
        }
    }

    static func score(target: String, heard: String) -> SpeechScore {
        let tw = words(target)
        let hw = words(heard)
        // Recognizers often split or join unfamiliar words, so also try neighbouring pairs.
        var candidates = hw
        if hw.count > 1 {
            for i in 0..<(hw.count - 1) { candidates.append(hw[i] + hw[i + 1]) }
        }
        let perWord = tw.map { w in (w, candidates.map { similarity(w, $0) }.max() ?? 0) }
        let mean = perWord.isEmpty ? 0 : perWord.map(\.1).reduce(0, +) / Double(perWord.count)
        let whole = similarity(target, heard)
        return SpeechScore(overall: min(1, 0.5 * whole + 0.5 * mean), words: perWord)
    }
}
