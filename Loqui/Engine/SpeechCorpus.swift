import CryptoKit
import Foundation

/// Every piece of Latin the app can read aloud, and the keys used to find its
/// pre-recorded audio. tools/audio/build_audio.py renders one clip per entry
/// and pronunciation style; Speaker looks clips up with `key(for:)`.
enum SpeechCorpus {
    /// The text that is actually recorded for a request: Unicode-composed, single-spaced.
    nonisolated static func normalize(_ text: String) -> String {
        text.precomposedStringWithCanonicalMapping
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }

    /// Stable file name for a clip (first 16 hex digits of SHA-1 of the normalized text).
    nonisolated static func key(for text: String) -> String {
        Insecure.SHA1.hash(data: Data(normalize(text).utf8))
            .prefix(8)
            .map { String(format: "%02x", $0) }
            .joined()
    }

    // Latin that lives in views rather than content files.
    static let greetings = ["Salvē! Bonum māne.", "Salvē! Quid agis?", "Salvē! Bonum vesperum."]
    static let settingsSample = "Gallia est omnis dīvīsa in partēs trēs."
    static let pronunciationExamples = [
        "amāta", "tenēre", "vīvit", "dōnō", "lūdus", "Caesar", "poena", "aurum",
        "Cicerō", "gēns", "vēnī vīdī vīcī", "iam", "nātiō", "agnus", "scientia", "rārus", "homō",
        "malum · mālum", "amāmus · puella · dominus · Cicerō",
    ]

    /// Columns whose cells are English (or numerals), never read aloud.
    nonisolated static let nonLatinColumns: Set<String> = ["Meaning", "English", "Roman numeral", "Case"]

    static func latinCells(_ table: DisplayTable) -> [String] {
        table.rows.flatMap { row in
            row.cells.enumerated().compactMap { i, cell in
                let column = i < table.columns.count ? table.columns[i] : ""
                return nonLatinColumns.contains(column) || cell == "—" || cell.isEmpty ? nil : cell
            }
        }
    }

    /// Reader words as the lookup sheet presents them.
    static func readerToken(_ token: Substring) -> String {
        String(token).trimmingCharacters(in: .punctuationCharacters.union(.symbols).union(.whitespaces))
    }

    static func all(content: ContentStore) -> [String] {
        var texts = Set<String>()
        func add(_ s: String?) {
            guard let s else { return }
            let n = normalize(s)
            if n.contains(where: \.isLetter) { texts.insert(n) }
        }
        func add(_ tables: [DisplayTable]) { latinCells(tables).forEach { add($0) } }
        func latinCells(_ tables: [DisplayTable]) -> [String] { tables.flatMap(Self.latinCells) }

        for w in content.words {
            add(w.la)
            add(w.bareHeadword)
            add(TableFactory.tables(for: w))
        }
        for lesson in content.lessons {
            add(lesson.latin)
            for section in lesson.sections {
                for spec in section.tables ?? [] { add(TableFactory.tables(for: spec, content: content)) }
            }
            for s in lesson.sentences { add(s.la) }
        }
        for p in content.phrases { add(p.la) }
        for r in content.readings {
            for line in r.lines {
                add(line.la)
                line.la.split(separator: " ").forEach { add(readerToken($0)) }
            }
        }
        for topic in GrammarTopic.all {
            for spec in topic.tables { add(TableFactory.tables(for: spec, content: content)) }
        }
        StaticTables.pronouns.values.forEach { add($0) }
        add(StaticTables.numbers)
        add([StaticTables.firstSecondEndings, StaticTables.allDeclensionEndings, StaticTables.personalEndings, StaticTables.questionWords])
        (greetings + pronunciationExamples + [settingsSample]).forEach { add($0) }
        return texts.sorted()
    }
}
