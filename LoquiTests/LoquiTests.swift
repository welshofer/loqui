import Foundation
import Testing
@testable import Loqui

@MainActor
struct MorphologyTests {
    let content = ContentStore()

    func noun(_ id: String) -> CaseTable { Morphology.decline(content.wordsByID[id]!)! }
    func verb(_ id: String) -> VerbTable { Morphology.conjugate(content.wordsByID[id]!)! }
    func adj(_ id: String) -> AdjectiveTable { Morphology.declineAdjective(content.wordsByID[id]!)! }

    @Test func firstDeclension() {
        let t = noun("puella")
        #expect(t.form(.gen, .pl) == "puellārum")
        #expect(t.form(.abl, .sg) == "puellā")
        #expect(t.form(.acc, .pl) == "puellās")
    }

    @Test func secondDeclension() {
        #expect(noun("servus").form(.voc, .sg) == "serve")
        #expect(noun("filius").form(.voc, .sg) == "fīlī")
        #expect(noun("ager").form(.acc, .sg) == "agrum")
        #expect(noun("puer").form(.gen, .pl) == "puerōrum")
        #expect(noun("bellum").form(.nom, .pl) == "bella")
    }

    @Test func thirdDeclension() {
        #expect(noun("rex").form(.acc, .sg) == "rēgem")
        #expect(noun("corpus").form(.nom, .pl) == "corpora")
        #expect(noun("civis").form(.gen, .pl) == "cīvium")
        #expect(noun("mare").form(.abl, .sg) == "marī")
        #expect(noun("mare").form(.nom, .pl) == "maria")
        #expect(noun("homo").form(.gen, .pl) == "hominum")
    }

    @Test func fourthAndFifth() {
        #expect(noun("manus").form(.dat, .sg) == "manuī")
        #expect(noun("cornu").form(.nom, .pl) == "cornua")
        #expect(noun("domus").form(.abl, .sg) == "domō")
        #expect(noun("dies").form(.gen, .sg) == "diēī")
        #expect(noun("res").form(.gen, .sg) == "reī")
        #expect(noun("spes").form(.acc, .sg) == "spem")
        #expect(noun("dies").form(.dat, .pl) == "diēbus")
    }

    @Test func verbs() {
        #expect(verb("amo").form(.future, person: 5) == "amābunt")
        #expect(verb("amo").form(.present, person: 2) == "amat")
        #expect(verb("moneo").form(.imperfect, person: 0) == "monēbam")
        #expect(verb("duco").form(.present, person: 5) == "dūcunt")
        #expect(verb("duco").form(.future, person: 2) == "dūcet")
        #expect(verb("duco").imperative?.first == "dūc")
        #expect(verb("capio").form(.present, person: 5) == "capiunt")
        #expect(verb("capio").form(.imperfect, person: 0) == "capiēbam")
        #expect(verb("audio").form(.future, person: 0) == "audiam")
        #expect(verb("audio").form(.present, person: 1) == "audīs")
        #expect(verb("venio").form(.perfect, person: 2) == "vēnit")
        #expect(verb("vinco").form(.pluperfect, person: 0) == "vīceram")
        #expect(verb("do").form(.present, person: 1) == "dās")
        #expect(verb("do").form(.present, person: 3) == "damus")
        #expect(verb("sum").form(.future, person: 5) == "erunt")
        #expect(verb("sum").form(.perfect, person: 0) == "fuī")
        #expect(verb("loquor").form(.present, person: 3) == "loquimur")
    }

    @Test func adjectives() {
        #expect(adj("bonus").f.form(.acc, .pl) == "bonās")
        #expect(adj("pulcher").m.form(.gen, .sg) == "pulchrī")
        #expect(adj("fortis").m.form(.abl, .sg) == "fortī")
        #expect(adj("fortis").n.form(.nom, .pl) == "fortia")
        #expect(adj("felix").n.form(.acc, .sg) == "fēlīx")
        #expect(adj("felix").m.form(.acc, .sg) == "fēlīcem")
        #expect(adj("acer").f.form(.nom, .sg) == "ācris")
    }

    @Test func lookupFindsForms() {
        #expect(content.lookup("puellārum").contains { $0.wordID == "puella" })
        #expect(content.lookup("RĒGEM,").contains { $0.wordID == "rex" })
        #expect(content.lookup("lunamque").contains { $0.wordID == "luna" })
        #expect(content.lookup("vicit").contains { $0.wordID == "vinco" })
    }
}

@MainActor
struct PhoneticsTests {
    @Test func stress() {
        #expect(LatinPhonetics.stressedVowel(of: "Cicerō") == "i")
        #expect(LatinPhonetics.stressedVowel(of: "amāmus") == "ā")
        #expect(LatinPhonetics.stressedVowel(of: "puella") == "e")
        #expect(LatinPhonetics.stressedVowel(of: "dominus") == "o")
        #expect(LatinPhonetics.stressedVowel(of: "tenebrae") == "e")
        #expect(LatinPhonetics.stressedVowel(of: "populusque") == "u")
    }

    @Test func classicalRespelling() {
        let s = LatinPhonetics.spokenForm("Vēnī, vīdī, vīcī.", style: .classical, markStress: true)
        #expect(s == "ueni, uidi, uichi.")
        #expect(LatinPhonetics.spokenForm("Caesar", style: .classical, markStress: true) == "caisar")
        #expect(LatinPhonetics.spokenForm("Cicerō", style: .classical, markStress: true) == "chìchero")
    }

    @Test func ecclesiasticalRespelling() {
        #expect(LatinPhonetics.spokenForm("Caesar", style: .ecclesiastical, markStress: false) == "cesar")
        #expect(LatinPhonetics.spokenForm("nātiō", style: .ecclesiastical, markStress: false) == "nazio")
    }

    @Test func speechScoring() {
        #expect(LatinPhonetics.score(target: "Vēnī, vīdī, vīcī", heard: "veni vidi vici").overall > 0.9)
        #expect(LatinPhonetics.score(target: "Vēnī, vīdī, vīcī", heard: "weni widi wiki").overall > 0.9)
        #expect(LatinPhonetics.score(target: "Carpe diem", heard: "buongiorno a tutti").overall < 0.5)
    }
}

@MainActor
struct ContentTests {
    let content = ContentStore()

    @Test func idsAreUnique() {
        #expect(Set(content.words.map(\.id)).count == content.words.count)
        #expect(Set(content.lessons.map(\.id)).count == content.lessons.count)
    }

    @Test func everyGrammaticalWordInflects() {
        for w in content.words {
            switch w.pos {
            case .noun: #expect(Morphology.decline(w) != nil, "noun \(w.id)")
            case .verb: #expect(Morphology.conjugate(w) != nil, "verb \(w.id)")
            case .adj: #expect(Morphology.declineAdjective(w) != nil, "adj \(w.id)")
            default: break
            }
        }
    }

    @Test func everyTableSpecResolves() {
        for lesson in content.lessons {
            for section in lesson.sections {
                for spec in section.tables ?? [] {
                    #expect(!TableFactory.tables(for: spec, content: content).isEmpty, "lesson \(lesson.id) \(spec)")
                }
            }
        }
        for topic in GrammarTopic.all {
            for spec in topic.tables {
                #expect(!TableFactory.tables(for: spec, content: content).isEmpty, "grammar \(topic.id) \(spec)")
            }
        }
    }

    @Test func everyLessonBuildsAPracticeSession() {
        for lesson in content.lessons {
            for _ in 0..<5 {
                let ex = QuizBuilder.exercises(for: lesson, content: content)
                #expect(ex.count >= 8, "lesson \(lesson.id) only made \(ex.count)")
                for e in ex {
                    if case let .choice(_, _, options, _, answer, _) = e.kind {
                        #expect(options.count >= 3 && options.indices.contains(answer), "lesson \(lesson.id): \(options)")
                    }
                }
            }
            if let drills = lesson.drills {
                for d in drills {
                    let made = (0..<10).compactMap { _ in QuizBuilder.drill(d, pool: content.words(through: lesson.id), content: content) }
                    #expect(!made.isEmpty, "lesson \(lesson.id) drill \(d.type) never produced a question")
                }
            }
        }
    }

    /// Writes the speech corpus for tools/audio/build_audio.py when
    /// TEST_RUNNER_LOQUI_CORPUS_OUT is set (xcodebuild passes it through as LOQUI_CORPUS_OUT).
    @Test func speechCorpus() throws {
        let texts = SpeechCorpus.all(content: content)
        #expect(texts.count > 1000)
        #expect(Set(texts.map(SpeechCorpus.key(for:))).count == texts.count, "key collision")
        #expect(texts.contains("rēgem") && texts.contains("Salvē! Bonum māne."))
        #expect(!texts.contains("who?"), "English cells must not be recorded")
        if let out = ProcessInfo.processInfo.environment["LOQUI_CORPUS_OUT"] {
            let entries = texts.map { ["text": $0, "key": SpeechCorpus.key(for: $0)] }
            let data = try JSONSerialization.data(withJSONObject: entries, options: [.prettyPrinted, .sortedKeys])
            try data.write(to: URL(fileURLWithPath: out))
        }
    }

    @Test func srsSchedules() {
        let c = CardState()
        let good = SRS.schedule(c, .good)
        #expect(good.interval == 1)
        let again = SRS.schedule(good, .again)
        #expect(again.reps == 0)
        #expect(again.due < Date.now.addingTimeInterval(3600))
    }
}
