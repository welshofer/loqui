import Foundation

/// A table ready for display: a title, column headers and labelled rows.
struct DisplayTable: Hashable, Identifiable {
    struct Row: Hashable {
        let label: String
        let cells: [String]
    }
    let title: String
    var subtitle: String? = nil
    let columns: [String]
    let rows: [Row]
    var id: String { title + (subtitle ?? "") + columns.joined() }
}

enum StaticTables {
    private static let caseLabels = ["Nominative", "Genitive", "Dative", "Accusative", "Ablative"]

    private static func rows(_ cells: [[String]]) -> [DisplayTable.Row] {
        zip(caseLabels, cells).map { DisplayTable.Row(label: $0, cells: $1) }
    }

    private static func gendered(_ title: String, sg: [[String]], pl: [[String]]) -> [DisplayTable] {
        [
            DisplayTable(title: title, subtitle: "Singular", columns: ["Masc.", "Fem.", "Neut."], rows: rows(sg)),
            DisplayTable(title: title, subtitle: "Plural", columns: ["Masc.", "Fem.", "Neut."], rows: rows(pl)),
        ]
    }

    static let pronouns: [String: [DisplayTable]] = [
        "ego": [DisplayTable(title: "ego / nōs — I, we", columns: ["Singular", "Plural"], rows: rows([
            ["ego", "nōs"], ["meī", "nostrum / nostrī"], ["mihi", "nōbīs"], ["mē", "nōs"], ["mē", "nōbīs"],
        ]))],
        "tu": [DisplayTable(title: "tū / vōs — you", columns: ["Singular", "Plural"], rows: rows([
            ["tū", "vōs"], ["tuī", "vestrum / vestrī"], ["tibi", "vōbīs"], ["tē", "vōs"], ["tē", "vōbīs"],
        ]))],
        "nos": [DisplayTable(title: "nōs — we", columns: ["Plural"], rows: rows([
            ["nōs"], ["nostrum / nostrī"], ["nōbīs"], ["nōs"], ["nōbīs"],
        ]))],
        "vos": [DisplayTable(title: "vōs — you (pl.)", columns: ["Plural"], rows: rows([
            ["vōs"], ["vestrum / vestrī"], ["vōbīs"], ["vōs"], ["vōbīs"],
        ]))],
        "is": gendered("is, ea, id — he, she, it; this, that",
            sg: [["is", "ea", "id"], ["eius", "eius", "eius"], ["eī", "eī", "eī"], ["eum", "eam", "id"], ["eō", "eā", "eō"]],
            pl: [["eī / iī", "eae", "ea"], ["eōrum", "eārum", "eōrum"], ["eīs / iīs", "eīs / iīs", "eīs / iīs"], ["eōs", "eās", "ea"], ["eīs / iīs", "eīs / iīs", "eīs / iīs"]]),
        "hic": gendered("hic, haec, hoc — this",
            sg: [["hic", "haec", "hoc"], ["huius", "huius", "huius"], ["huic", "huic", "huic"], ["hunc", "hanc", "hoc"], ["hōc", "hāc", "hōc"]],
            pl: [["hī", "hae", "haec"], ["hōrum", "hārum", "hōrum"], ["hīs", "hīs", "hīs"], ["hōs", "hās", "haec"], ["hīs", "hīs", "hīs"]]),
        "ille": gendered("ille, illa, illud — that",
            sg: [["ille", "illa", "illud"], ["illīus", "illīus", "illīus"], ["illī", "illī", "illī"], ["illum", "illam", "illud"], ["illō", "illā", "illō"]],
            pl: [["illī", "illae", "illa"], ["illōrum", "illārum", "illōrum"], ["illīs", "illīs", "illīs"], ["illōs", "illās", "illa"], ["illīs", "illīs", "illīs"]]),
        "qui": gendered("quī, quae, quod — who, which, that",
            sg: [["quī", "quae", "quod"], ["cuius", "cuius", "cuius"], ["cui", "cui", "cui"], ["quem", "quam", "quod"], ["quō", "quā", "quō"]],
            pl: [["quī", "quae", "quae"], ["quōrum", "quārum", "quōrum"], ["quibus", "quibus", "quibus"], ["quōs", "quās", "quae"], ["quibus", "quibus", "quibus"]]),
        "ipse": gendered("ipse, ipsa, ipsum — -self, the very",
            sg: [["ipse", "ipsa", "ipsum"], ["ipsīus", "ipsīus", "ipsīus"], ["ipsī", "ipsī", "ipsī"], ["ipsum", "ipsam", "ipsum"], ["ipsō", "ipsā", "ipsō"]],
            pl: [["ipsī", "ipsae", "ipsa"], ["ipsōrum", "ipsārum", "ipsōrum"], ["ipsīs", "ipsīs", "ipsīs"], ["ipsōs", "ipsās", "ipsa"], ["ipsīs", "ipsīs", "ipsīs"]]),
        "sui": [DisplayTable(title: "suī — himself, herself, itself, themselves", subtitle: "Same forms in singular and plural", columns: ["Sg. & Pl."], rows: rows([
            ["—"], ["suī"], ["sibi"], ["sē / sēsē"], ["sē / sēsē"],
        ]))],
        "quis": [DisplayTable(title: "quis, quid — who? what?", subtitle: "Singular (plural like quī, quae, quae)", columns: ["Masc. / Fem.", "Neut."], rows: rows([
            ["quis", "quid"], ["cuius", "cuius"], ["cui", "cui"], ["quem", "quid"], ["quō", "quō"],
        ]))],
    ]

    static let numbers: [DisplayTable] = [
        DisplayTable(title: "ūnus, duo, trēs — one, two, three", subtitle: "The only common numbers that decline", columns: ["ūnus (m/f/n)", "duo (m/f/n)", "trēs (m+f / n)"], rows: rows([
            ["ūnus, ūna, ūnum", "duo, duae, duo", "trēs, tria"],
            ["ūnīus", "duōrum, duārum, duōrum", "trium"],
            ["ūnī", "duōbus, duābus, duōbus", "tribus"],
            ["ūnum, ūnam, ūnum", "duōs, duās, duo", "trēs, tria"],
            ["ūnō, ūnā, ūnō", "duōbus, duābus, duōbus", "tribus"],
        ])),
        DisplayTable(title: "Counting", columns: ["Latin", "Roman numeral"], rows: [
            .init(label: "1", cells: ["ūnus", "I"]), .init(label: "2", cells: ["duo", "II"]),
            .init(label: "3", cells: ["trēs", "III"]), .init(label: "4", cells: ["quattuor", "IV"]),
            .init(label: "5", cells: ["quīnque", "V"]), .init(label: "6", cells: ["sex", "VI"]),
            .init(label: "7", cells: ["septem", "VII"]), .init(label: "8", cells: ["octō", "VIII"]),
            .init(label: "9", cells: ["novem", "IX"]), .init(label: "10", cells: ["decem", "X"]),
            .init(label: "11", cells: ["ūndecim", "XI"]), .init(label: "12", cells: ["duodecim", "XII"]),
            .init(label: "20", cells: ["vīgintī", "XX"]), .init(label: "30", cells: ["trīgintā", "XXX"]),
            .init(label: "50", cells: ["quīnquāgintā", "L"]), .init(label: "100", cells: ["centum", "C"]),
            .init(label: "500", cells: ["quīngentī", "D"]), .init(label: "1000", cells: ["mīlle", "M"]),
        ]),
    ]

    static let firstSecondEndings = DisplayTable(title: "1st & 2nd declension endings", columns: ["1st sg.", "2nd sg.", "1st pl.", "2nd pl."], rows: rows([
        ["-a", "-us / -um", "-ae", "-ī / -a"],
        ["-ae", "-ī", "-ārum", "-ōrum"],
        ["-ae", "-ō", "-īs", "-īs"],
        ["-am", "-um", "-ās", "-ōs / -a"],
        ["-ā", "-ō", "-īs", "-īs"],
    ]))

    static let allDeclensionEndings = DisplayTable(title: "All five declensions (masc./fem.)", columns: ["1st", "2nd", "3rd", "4th", "5th"], rows: [
        .init(label: "Nom. sg.", cells: ["-a", "-us", "—", "-us", "-ēs"]),
        .init(label: "Gen. sg.", cells: ["-ae", "-ī", "-is", "-ūs", "-eī"]),
        .init(label: "Dat. sg.", cells: ["-ae", "-ō", "-ī", "-uī", "-eī"]),
        .init(label: "Acc. sg.", cells: ["-am", "-um", "-em", "-um", "-em"]),
        .init(label: "Abl. sg.", cells: ["-ā", "-ō", "-e", "-ū", "-ē"]),
        .init(label: "Nom. pl.", cells: ["-ae", "-ī", "-ēs", "-ūs", "-ēs"]),
        .init(label: "Gen. pl.", cells: ["-ārum", "-ōrum", "-um", "-uum", "-ērum"]),
        .init(label: "Dat. pl.", cells: ["-īs", "-īs", "-ibus", "-ibus", "-ēbus"]),
        .init(label: "Acc. pl.", cells: ["-ās", "-ōs", "-ēs", "-ūs", "-ēs"]),
        .init(label: "Abl. pl.", cells: ["-īs", "-īs", "-ibus", "-ibus", "-ēbus"]),
    ])

    static let personalEndings = DisplayTable(title: "Personal endings (active)", columns: ["Ending", "Meaning"], rows: [
        .init(label: "1st sg.", cells: ["-ō / -m", "I"]),
        .init(label: "2nd sg.", cells: ["-s", "you"]),
        .init(label: "3rd sg.", cells: ["-t", "he, she, it"]),
        .init(label: "1st pl.", cells: ["-mus", "we"]),
        .init(label: "2nd pl.", cells: ["-tis", "you (pl.)"]),
        .init(label: "3rd pl.", cells: ["-nt", "they"]),
    ])

    static let questionWords = DisplayTable(title: "Question words", columns: ["Latin", "English"], rows: [
        .init(label: "Who?", cells: ["quis?", "who?"]),
        .init(label: "What?", cells: ["quid?", "what?"]),
        .init(label: "Where?", cells: ["ubi?", "where?"]),
        .init(label: "Where to?", cells: ["quō?", "where to? whither?"]),
        .init(label: "From where?", cells: ["unde?", "from where? whence?"]),
        .init(label: "When?", cells: ["quandō?", "when?"]),
        .init(label: "Why?", cells: ["cūr?", "why?"]),
        .init(label: "How?", cells: ["quōmodo?", "how? in what way?"]),
        .init(label: "How many?", cells: ["quot?", "how many?"]),
        .init(label: "Yes/no?", cells: ["-ne", "neutral question"]),
        .init(label: "Surely…?", cells: ["nōnne", "expects “yes”"]),
        .init(label: "Surely not…?", cells: ["num", "expects “no”"]),
    ])
}
