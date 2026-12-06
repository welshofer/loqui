import Foundation

// MARK: - Grammatical categories

enum GramCase: String, CaseIterable, Codable, Hashable {
    case nom, gen, dat, acc, abl, voc

    var name: String {
        switch self {
        case .nom: "Nominative"
        case .gen: "Genitive"
        case .dat: "Dative"
        case .acc: "Accusative"
        case .abl: "Ablative"
        case .voc: "Vocative"
        }
    }

    var short: String { String(name.prefix(3)) + "." }

    var role: String {
        switch self {
        case .nom: "subject"
        case .gen: "of — possession"
        case .dat: "to / for — indirect object"
        case .acc: "direct object; motion toward"
        case .abl: "by, with, from, in"
        case .voc: "calling someone"
        }
    }
}

enum GramNumber: String, CaseIterable, Codable, Hashable {
    case sg, pl
    var name: String { self == .sg ? "Singular" : "Plural" }
}

enum Gender: String, CaseIterable {
    case m, f, n
    var name: String {
        switch self {
        case .m: "Masculine"
        case .f: "Feminine"
        case .n: "Neuter"
        }
    }
}

enum Tense: String, CaseIterable, Codable, Hashable {
    case present, imperfect, future, perfect, pluperfect, futurePerfect

    var name: String {
        switch self {
        case .present: "Present"
        case .imperfect: "Imperfect"
        case .future: "Future"
        case .perfect: "Perfect"
        case .pluperfect: "Pluperfect"
        case .futurePerfect: "Future Perfect"
        }
    }

    /// A short English pattern for the tense, using "love" as the model.
    var gloss: String {
        switch self {
        case .present: "I love, I am loving"
        case .imperfect: "I was loving, I used to love"
        case .future: "I will love"
        case .perfect: "I loved, I have loved"
        case .pluperfect: "I had loved"
        case .futurePerfect: "I will have loved"
        }
    }
}

let personPronouns = ["I", "you", "he / she / it", "we", "you (pl.)", "they"]
let personLabels = ["1st sg.", "2nd sg.", "3rd sg.", "1st pl.", "2nd pl.", "3rd pl."]

enum Conjugation: String, CaseIterable {
    case first = "1", second = "2", third = "3", thirdIO = "3io", fourth = "4", irregular = "irr"

    var name: String {
        switch self {
        case .first: "1st conjugation"
        case .second: "2nd conjugation"
        case .third: "3rd conjugation"
        case .thirdIO: "3rd conjugation (-iō)"
        case .fourth: "4th conjugation"
        case .irregular: "Irregular"
        }
    }
}

// MARK: - Paradigms

struct CaseTable: Hashable {
    var sg: [GramCase: String]
    var pl: [GramCase: String]

    func form(_ c: GramCase, _ n: GramNumber) -> String {
        (n == .sg ? sg : pl)[c] ?? "—"
    }

    var allForms: [String] {
        GramNumber.allCases.flatMap { n in GramCase.allCases.map { form($0, n) } }
    }

    /// The vocative only deserves its own row when it differs from the nominative.
    var vocativeDiffers: Bool {
        sg[.voc] != sg[.nom] || pl[.voc] != pl[.nom]
    }
}

struct AdjectiveTable: Hashable {
    var m: CaseTable
    var f: CaseTable
    var n: CaseTable

    func table(for g: Gender) -> CaseTable {
        switch g {
        case .m: m
        case .f: f
        case .n: n
        }
    }
}

struct VerbTable: Hashable {
    var conjugation: Conjugation
    var tenses: [Tense: [String]]
    var imperative: [String]?        // [singular, plural]
    var infinitive: String
    var perfectInfinitive: String?
    var isDeponent = false

    func form(_ t: Tense, person: Int) -> String {
        tenses[t]?[safe: person] ?? "—"
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

// MARK: - Engine

enum Morphology {
    static func strip(_ s: String, _ suffix: String) -> String {
        s.hasSuffix(suffix) ? String(s.dropLast(suffix.count)) : s
    }

    /// amā → ama, monē → mone, audī → audi
    static func shortenLast(_ s: String) -> String {
        let map: [Character: Character] = ["ā": "a", "ē": "e", "ī": "i", "ō": "o", "ū": "u"]
        guard let last = s.last, let short = map[last] else { return s }
        return String(s.dropLast()) + String(short)
    }

    // MARK: Nouns

    static func declension(of w: Word) -> Int? {
        guard w.pos == .noun, let gen = w.gen else { return nil }
        if gen.hasSuffix("ae") { return 1 }
        if (gen.hasSuffix("ēī") || gen.hasSuffix("eī")) && w.la.hasSuffix("ēs") { return 5 }
        if gen.hasSuffix("ī") { return 2 }
        if gen.hasSuffix("is") { return 3 }
        if gen.hasSuffix("ūs") { return 4 }
        return nil
    }

    static func firstDeclension(nom: String, stem s: String) -> CaseTable {
        CaseTable(
            sg: [.nom: nom, .gen: s + "ae", .dat: s + "ae", .acc: s + "am", .abl: s + "ā", .voc: nom],
            pl: [.nom: s + "ae", .gen: s + "ārum", .dat: s + "īs", .acc: s + "ās", .abl: s + "īs", .voc: s + "ae"]
        )
    }

    static func secondDeclension(nom: String, stem s: String, neuter: Bool, isNoun: Bool) -> CaseTable {
        if neuter {
            return CaseTable(
                sg: [.nom: nom, .gen: s + "ī", .dat: s + "ō", .acc: nom, .abl: s + "ō", .voc: nom],
                pl: [.nom: s + "a", .gen: s + "ōrum", .dat: s + "īs", .acc: s + "a", .abl: s + "īs", .voc: s + "a"]
            )
        }
        let voc: String
        if isNoun && nom.hasSuffix("ius") {
            voc = strip(nom, "ius") + "ī"
        } else if nom.hasSuffix("us") {
            voc = s + "e"
        } else {
            voc = nom
        }
        return CaseTable(
            sg: [.nom: nom, .gen: s + "ī", .dat: s + "ō", .acc: s + "um", .abl: s + "ō", .voc: voc],
            pl: [.nom: s + "ī", .gen: s + "ōrum", .dat: s + "īs", .acc: s + "ōs", .abl: s + "īs", .voc: s + "ī"]
        )
    }

    static func decline(_ w: Word) -> CaseTable? {
        guard let d = declension(of: w), let gen = w.gen else { return nil }
        let nom = w.la
        let neuter = w.g == "n"
        var t: CaseTable
        switch d {
        case 1:
            t = firstDeclension(nom: nom, stem: strip(gen, "ae"))
        case 2:
            t = secondDeclension(nom: nom, stem: strip(gen, "ī"), neuter: neuter, isNoun: true)
        case 3:
            let s = strip(gen, "is")
            let iStem = w.i == true
            if neuter {
                let npl = iStem ? s + "ia" : s + "a"
                t = CaseTable(
                    sg: [.nom: nom, .gen: s + "is", .dat: s + "ī", .acc: nom, .abl: iStem ? s + "ī" : s + "e", .voc: nom],
                    pl: [.nom: npl, .gen: iStem ? s + "ium" : s + "um", .dat: s + "ibus", .acc: npl, .abl: s + "ibus", .voc: npl]
                )
            } else {
                t = CaseTable(
                    sg: [.nom: nom, .gen: s + "is", .dat: s + "ī", .acc: s + "em", .abl: s + "e", .voc: nom],
                    pl: [.nom: s + "ēs", .gen: iStem ? s + "ium" : s + "um", .dat: s + "ibus", .acc: s + "ēs", .abl: s + "ibus", .voc: s + "ēs"]
                )
            }
        case 4:
            let s = strip(gen, "ūs")
            if neuter {
                t = CaseTable(
                    sg: [.nom: nom, .gen: s + "ūs", .dat: s + "ū", .acc: s + "ū", .abl: s + "ū", .voc: s + "ū"],
                    pl: [.nom: s + "ua", .gen: s + "uum", .dat: s + "ibus", .acc: s + "ua", .abl: s + "ibus", .voc: s + "ua"]
                )
            } else {
                t = CaseTable(
                    sg: [.nom: nom, .gen: s + "ūs", .dat: s + "uī", .acc: s + "um", .abl: s + "ū", .voc: nom],
                    pl: [.nom: s + "ūs", .gen: s + "uum", .dat: s + "ibus", .acc: s + "ūs", .abl: s + "ibus", .voc: s + "ūs"]
                )
            }
        case 5:
            let ending = gen.hasSuffix("ēī") ? "ēī" : "eī"
            let s = strip(gen, ending)
            let e = ending == "ēī" ? "ē" : "e"
            t = CaseTable(
                sg: [.nom: nom, .gen: s + e + "ī", .dat: s + e + "ī", .acc: s + "em", .abl: s + "ē", .voc: nom],
                pl: [.nom: s + "ēs", .gen: s + "ērum", .dat: s + "ēbus", .acc: s + "ēs", .abl: s + "ēbus", .voc: s + "ēs"]
            )
        default:
            return nil
        }
        // Overrides such as "abl.sg": "domō"
        for (key, value) in w.ovr ?? [:] {
            let parts = key.split(separator: ".").map(String.init)
            guard parts.count == 2, let c = GramCase(rawValue: parts[0]), let n = GramNumber(rawValue: parts[1]) else { continue }
            if n == .sg { t.sg[c] = value } else { t.pl[c] = value }
        }
        return t
    }

    // MARK: Adjectives

    static func declineAdjective(_ w: Word) -> AdjectiveTable? {
        guard w.pos == .adj, let forms = w.forms, forms.count >= 2 else { return nil }
        if forms.count == 3, forms[1].hasSuffix("a") {
            // 1st/2nd declension: bonus, bona, bonum · pulcher, pulchra, pulchrum
            let s = strip(forms[1], "a")
            return AdjectiveTable(
                m: secondDeclension(nom: forms[0], stem: s, neuter: false, isNoun: false),
                f: firstDeclension(nom: forms[1], stem: s),
                n: secondDeclension(nom: forms[2], stem: s, neuter: true, isNoun: false)
            )
        }
        // 3rd declension (i-stem)
        let s: String, nomM: String, nomF: String, nomN: String
        if forms.count == 3 {               // ācer, ācris, ācre
            s = strip(forms[1], "is"); nomM = forms[0]; nomF = forms[1]; nomN = forms[2]
        } else if forms[1].hasSuffix("is") && !forms[0].hasSuffix("is") {  // fēlīx, fēlīcis
            s = strip(forms[1], "is"); nomM = forms[0]; nomF = forms[0]; nomN = forms[0]
        } else {                            // fortis, forte
            s = strip(forms[1], "e"); nomM = forms[0]; nomF = forms[0]; nomN = forms[1]
        }
        func mf(_ nom: String) -> CaseTable {
            CaseTable(
                sg: [.nom: nom, .gen: s + "is", .dat: s + "ī", .acc: s + "em", .abl: s + "ī", .voc: nom],
                pl: [.nom: s + "ēs", .gen: s + "ium", .dat: s + "ibus", .acc: s + "ēs", .abl: s + "ibus", .voc: s + "ēs"]
            )
        }
        let n = CaseTable(
            sg: [.nom: nomN, .gen: s + "is", .dat: s + "ī", .acc: nomN, .abl: s + "ī", .voc: nomN],
            pl: [.nom: s + "ia", .gen: s + "ium", .dat: s + "ibus", .acc: s + "ia", .abl: s + "ibus", .voc: s + "ia"]
        )
        return AdjectiveTable(m: mf(nomM), f: mf(nomF), n: n)
    }

    // MARK: Verbs

    static func conjugation(of w: Word) -> Conjugation? {
        guard w.pos == .verb, let pp = w.pp, pp.count >= 2 else { return nil }
        if IrregularVerbs.table[w.id] != nil { return .irregular }
        let inf = pp[1]
        if inf.hasSuffix("āre") || inf.hasSuffix("are") { return .first }
        if inf.hasSuffix("ēre") { return .second }
        if inf.hasSuffix("īre") { return .fourth }
        if inf.hasSuffix("ere") { return pp[0].hasSuffix("iō") ? .thirdIO : .third }
        return nil
    }

    nonisolated static func perfectSystem(stem ps: String) -> [Tense: [String]] {
        [
            .perfect: ["ī", "istī", "it", "imus", "istis", "ērunt"].map { ps + $0 },
            .pluperfect: ["eram", "erās", "erat", "erāmus", "erātis", "erant"].map { ps + $0 },
            .futurePerfect: ["erō", "eris", "erit", "erimus", "eritis", "erint"].map { ps + $0 },
        ]
    }

    static func conjugate(_ w: Word) -> VerbTable? {
        guard let c = conjugation(of: w), let pp = w.pp else { return nil }
        if c == .irregular, let irr = IrregularVerbs.table[w.id] {
            return irr
        }
        let first = pp[0]
        let inf = pp[1]
        var tenses: [Tense: [String]] = [:]
        var imperative: [String]

        switch c {
        case .first, .second:
            let st = strip(inf, "re")        // amā, monē
            let sh = shortenLast(st)         // ama, mone
            tenses[.present] = [first, st + "s", sh + "t", st + "mus", st + "tis", sh + "nt"]
            tenses[.imperfect] = ["bam", "bās", "bat", "bāmus", "bātis", "bant"].map { st + $0 }
            tenses[.future] = ["bō", "bis", "bit", "bimus", "bitis", "bunt"].map { st + $0 }
            imperative = [st, st + "te"]
        case .third, .thirdIO:
            let b = strip(inf, "ere")        // reg, cap
            let io = c == .thirdIO
            tenses[.present] = [first, b + "is", b + "it", b + "imus", b + "itis", b + (io ? "iunt" : "unt")]
            let impStem = b + (io ? "iē" : "ē")
            tenses[.imperfect] = ["bam", "bās", "bat", "bāmus", "bātis", "bant"].map { impStem + $0 }
            let futStem = b + (io ? "i" : "")
            tenses[.future] = ["am", "ēs", "et", "ēmus", "ētis", "ent"].map { futStem + $0 }
            imperative = [b + "e", b + "ite"]
        case .fourth:
            let st = strip(inf, "re")        // audī
            let sh = shortenLast(st)         // audi
            tenses[.present] = [first, st + "s", sh + "t", st + "mus", st + "tis", sh + "unt"]
            tenses[.imperfect] = ["bam", "bās", "bat", "bāmus", "bātis", "bant"].map { sh + "ē" + $0 }
            tenses[.future] = ["am", "ēs", "et", "ēmus", "ētis", "ent"].map { sh + $0 }
            imperative = [st, st + "te"]
        case .irregular:
            return nil
        }

        var perfectInfinitive: String?
        if pp.count >= 3, pp[2] != "—", pp[2].hasSuffix("ī") {
            let ps = strip(pp[2], "ī")
            tenses.merge(perfectSystem(stem: ps)) { a, _ in a }
            perfectInfinitive = ps + "isse"
        }

        // Overrides: "present.1": "dās", "imp.sg": "dīc"
        for (key, value) in w.ovr ?? [:] {
            let parts = key.split(separator: ".").map(String.init)
            guard parts.count == 2 else { continue }
            if parts[0] == "imp" {
                imperative[parts[1] == "sg" ? 0 : 1] = value
            } else if let t = Tense(rawValue: parts[0]), let i = Int(parts[1]), tenses[t] != nil, i < 6 {
                tenses[t]![i] = value
            }
        }

        return VerbTable(conjugation: c, tenses: tenses, imperative: imperative, infinitive: inf, perfectInfinitive: perfectInfinitive)
    }

    // MARK: Form index (for tap-to-look-up)

    /// Every form a word can take, with a description of what it is.
    static func analyses(of w: Word) -> [(form: String, parse: String)] {
        var out: [(String, String)] = []
        switch w.pos {
        case .noun:
            if let t = decline(w) {
                for n in GramNumber.allCases {
                    for c in GramCase.allCases where !(c == .voc && t.form(.voc, n) == t.form(.nom, n)) {
                        out.append((t.form(c, n), "\(c.name.lowercased()) \(n.name.lowercased())"))
                    }
                }
            } else {
                out.append((w.la, "noun"))
            }
        case .adj:
            if let a = declineAdjective(w) {
                for g in Gender.allCases {
                    let t = a.table(for: g)
                    for n in GramNumber.allCases {
                        for c in GramCase.allCases where c != .voc {
                            out.append((t.form(c, n), "\(g.name.lowercased()) \(c.name.lowercased()) \(n.name.lowercased())"))
                        }
                    }
                }
            }
        case .verb:
            if let v = conjugate(w) {
                for t in Tense.allCases {
                    for (i, f) in (v.tenses[t] ?? []).enumerated() {
                        out.append((f, "\(t.name.lowercased()), \(personLabels[i]) (\(personPronouns[i]))"))
                    }
                }
                if let imp = v.imperative {
                    out.append((imp[0], "command, singular"))
                    if imp.count > 1 { out.append((imp[1], "command, plural")) }
                }
                out.append((v.infinitive, "infinitive (to …)"))
                if let p = v.perfectInfinitive { out.append((p, "perfect infinitive (to have …)")) }
            }
        case .pron:
            if let tables = StaticTables.pronouns[w.id] {
                for t in tables {
                    for row in t.rows {
                        for (ci, cell) in row.cells.enumerated() {
                            for variant in cell.components(separatedBy: " / ") where variant != "—" {
                                let col = t.columns[safe: ci] ?? ""
                                out.append((variant, "\(row.label.lowercased()) \(col.lowercased())".trimmingCharacters(in: .whitespaces)))
                            }
                        }
                    }
                }
            } else {
                out.append((w.la, "pronoun"))
            }
        default:
            for part in w.la.components(separatedBy: ", ") {
                out.append((part.trimmingCharacters(in: CharacterSet(charactersIn: "!?.-")), w.pos.label.lowercased()))
            }
        }
        return out
    }
}

struct FormHit: Hashable, Identifiable {
    let wordID: String
    let form: String
    let parses: [String]
    var id: String { wordID + "|" + form }
}

// MARK: - Irregular verbs

enum IrregularVerbs {
    static let table: [String: VerbTable] = {
        var t: [String: VerbTable] = [:]

        func make(_ present: [String], _ imperfect: [String], _ future: [String], perfectStem: String?, imperative: [String]?, infinitive: String) -> VerbTable {
            var tenses: [Tense: [String]] = [.present: present, .imperfect: imperfect, .future: future]
            var perfInf: String?
            if let ps = perfectStem {
                tenses.merge(Morphology.perfectSystem(stem: ps)) { a, _ in a }
                perfInf = ps + "isse"
            }
            return VerbTable(conjugation: .irregular, tenses: tenses, imperative: imperative, infinitive: infinitive, perfectInfinitive: perfInf)
        }

        t["sum"] = make(
            ["sum", "es", "est", "sumus", "estis", "sunt"],
            ["eram", "erās", "erat", "erāmus", "erātis", "erant"],
            ["erō", "eris", "erit", "erimus", "eritis", "erunt"],
            perfectStem: "fu", imperative: ["es", "este"], infinitive: "esse")
        t["possum"] = make(
            ["possum", "potes", "potest", "possumus", "potestis", "possunt"],
            ["poteram", "poterās", "poterat", "poterāmus", "poterātis", "poterant"],
            ["poterō", "poteris", "poterit", "poterimus", "poteritis", "poterunt"],
            perfectStem: "potu", imperative: nil, infinitive: "posse")
        var eo = make(
            ["eō", "īs", "it", "īmus", "ītis", "eunt"],
            ["ībam", "ībās", "ībat", "ībāmus", "ībātis", "ībant"],
            ["ībō", "ībis", "ībit", "ībimus", "ībitis", "ībunt"],
            perfectStem: "i", imperative: ["ī", "īte"], infinitive: "īre")
        eo.tenses[.perfect] = ["iī", "īstī", "iit", "iimus", "īstis", "iērunt"]
        eo.perfectInfinitive = "īsse"
        t["eo"] = eo
        t["volo"] = make(
            ["volō", "vīs", "vult", "volumus", "vultis", "volunt"],
            ["volēbam", "volēbās", "volēbat", "volēbāmus", "volēbātis", "volēbant"],
            ["volam", "volēs", "volet", "volēmus", "volētis", "volent"],
            perfectStem: "volu", imperative: nil, infinitive: "velle")
        t["nolo"] = make(
            ["nōlō", "nōn vīs", "nōn vult", "nōlumus", "nōn vultis", "nōlunt"],
            ["nōlēbam", "nōlēbās", "nōlēbat", "nōlēbāmus", "nōlēbātis", "nōlēbant"],
            ["nōlam", "nōlēs", "nōlet", "nōlēmus", "nōlētis", "nōlent"],
            perfectStem: "nōlu", imperative: ["nōlī", "nōlīte"], infinitive: "nōlle")
        t["fero"] = make(
            ["ferō", "fers", "fert", "ferimus", "fertis", "ferunt"],
            ["ferēbam", "ferēbās", "ferēbat", "ferēbāmus", "ferēbātis", "ferēbant"],
            ["feram", "ferēs", "feret", "ferēmus", "ferētis", "ferent"],
            perfectStem: "tul", imperative: ["fer", "ferte"], infinitive: "ferre")

        // loquor — the deponent verb this app is named after: passive forms, active meaning.
        var loquor = VerbTable(
            conjugation: .irregular,
            tenses: [
                .present: ["loquor", "loqueris", "loquitur", "loquimur", "loquiminī", "loquuntur"],
                .imperfect: ["loquēbar", "loquēbāris", "loquēbātur", "loquēbāmur", "loquēbāminī", "loquēbantur"],
                .future: ["loquar", "loquēris", "loquētur", "loquēmur", "loquēminī", "loquentur"],
            ],
            imperative: ["loquere", "loquiminī"],
            infinitive: "loquī",
            perfectInfinitive: "locūtus esse",
            isDeponent: true)
        let sumP = ["sum", "es", "est", "sumus", "estis", "sunt"]
        let erasP = ["eram", "erās", "erat", "erāmus", "erātis", "erant"]
        let eroP = ["erō", "eris", "erit", "erimus", "eritis", "erunt"]
        func participle(_ i: Int) -> String { i < 3 ? "locūtus" : "locūtī" }
        loquor.tenses[.perfect] = sumP.indices.map { "\(participle($0)) \(sumP[$0])" }
        loquor.tenses[.pluperfect] = erasP.indices.map { "\(participle($0)) \(erasP[$0])" }
        loquor.tenses[.futurePerfect] = eroP.indices.map { "\(participle($0)) \(eroP[$0])" }
        t["loquor"] = loquor
        return t
    }()
}
