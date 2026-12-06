import Foundation

/// Builds display tables from lesson table specs and dictionary entries.
enum TableFactory {
    static func tables(for spec: TableSpec, content: ContentStore) -> [DisplayTable] {
        switch spec.kind {
        case "noun", "adj", "verb", "pronoun":
            guard let id = spec.word, let w = content.wordsByID[id] else { return [] }
            let tenses = spec.tenses?.compactMap(Tense.init(rawValue:))
            return tables(for: w, tenses: tenses, includeExtras: tenses == nil)
        case "endings":
            switch spec.title {
            case "all": return [StaticTables.allDeclensionEndings]
            case "personal": return [StaticTables.personalEndings]
            case "questions": return [StaticTables.questionWords]
            case "numbers": return StaticTables.numbers
            default: return [StaticTables.firstSecondEndings]
            }
        case "custom":
            guard let columns = spec.columns, let rows = spec.rows else { return [] }
            return [DisplayTable(
                title: spec.title ?? "",
                columns: columns,
                rows: rows.map { DisplayTable.Row(label: $0.first ?? "", cells: Array($0.dropFirst())) }
            )]
        default:
            return []
        }
    }

    static func tables(for w: Word, tenses: [Tense]? = nil, includeExtras: Bool = true) -> [DisplayTable] {
        switch w.pos {
        case .noun:
            guard let t = Morphology.decline(w) else { return [] }
            return [nounTable(w.dictionaryForm, t)]
        case .adj:
            guard let a = Morphology.declineAdjective(w) else { return [] }
            return GramNumber.allCases.map { n in
                let cases = GramCase.allCases.filter { c in
                    c != .voc || Gender.allCases.contains { a.table(for: $0).form(.voc, n) != a.table(for: $0).form(.nom, n) }
                }
                return DisplayTable(
                    title: w.dictionaryForm, subtitle: n.name,
                    columns: ["Masc.", "Fem.", "Neut."],
                    rows: cases.map { c in .init(label: c.name, cells: Gender.allCases.map { a.table(for: $0).form(c, n) }) }
                )
            }
        case .verb:
            guard let v = Morphology.conjugate(w) else { return [] }
            return verbTables(w, v, tenses: tenses, includeExtras: includeExtras)
        case .pron:
            return StaticTables.pronouns[w.id] ?? []
        default:
            return []
        }
    }

    static func nounTable(_ title: String, _ t: CaseTable) -> DisplayTable {
        let cases = GramCase.allCases.filter { $0 != .voc || t.vocativeDiffers }
        return DisplayTable(
            title: title,
            columns: ["Singular", "Plural"],
            rows: cases.map { .init(label: $0.name, cells: [t.form($0, .sg), t.form($0, .pl)]) }
        )
    }

    static func verbTables(_ w: Word, _ v: VerbTable, tenses: [Tense]?, includeExtras: Bool) -> [DisplayTable] {
        let wanted = (tenses ?? Tense.allCases).filter { v.tenses[$0] != nil }
        var out: [DisplayTable] = []
        // Group tenses in threes so tables stay readable on a phone.
        let groups = stride(from: 0, to: wanted.count, by: 3).map { Array(wanted[$0..<min($0 + 3, wanted.count)]) }
        for (gi, group) in groups.enumerated() {
            out.append(DisplayTable(
                title: w.pp?.first ?? w.la,
                subtitle: groups.count > 1 ? (gi == 0 ? "Present system" : "Perfect system") : group.map(\.name).joined(separator: ", "),
                columns: group.map(\.name),
                rows: (0..<6).map { p in .init(label: personPronouns[p], cells: group.map { v.form($0, person: p) }) }
            ))
        }
        if includeExtras {
            var rows: [DisplayTable.Row] = [.init(label: "Present infinitive", cells: [v.infinitive])]
            if let p = v.perfectInfinitive { rows.append(.init(label: "Perfect infinitive", cells: [p])) }
            if let imp = v.imperative {
                rows.append(.init(label: "Command (sg.)", cells: [imp[0]]))
                if imp.count > 1 { rows.append(.init(label: "Command (pl.)", cells: [imp[1]])) }
            }
            out.append(DisplayTable(title: w.pp?.first ?? w.la, subtitle: "Infinitives & commands", columns: ["Form"], rows: rows))
        }
        return out
    }
}
