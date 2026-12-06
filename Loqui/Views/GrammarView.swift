import SwiftUI

struct GrammarTopic: Identifiable, Hashable {
    let id: String
    let group: String
    let title: String
    let latin: String
    let symbol: String
    let body: String
    let tables: [TableSpec]

    static func word(_ id: String, _ tenses: [String]? = nil) -> TableSpec {
        TableSpec(kind: "noun", word: id, tenses: tenses)
    }

    static let all: [GrammarTopic] = [
        GrammarTopic(id: "cases", group: "Nouns", title: "The Case System", latin: "Cāsūs", symbol: "square.grid.3x2",
            body: """
            Latin shows a noun’s job in the sentence with its **ending**, not its position. That’s why word order is so free: *Puella rosam amat*, *Rosam puella amat* and *Amat puella rosam* all mean “the girl loves the rose.”

            • **Nominative** — the subject: *puella* cantat, “the girl sings.”
            • **Genitive** — “of”, possession: liber *puellae*, “the girl’s book.”
            • **Dative** — “to / for”, the indirect object: rosam *puellae* dō, “I give a rose to the girl.”
            • **Accusative** — the direct object, and motion toward: *puellam* videō, “I see the girl.”
            • **Ablative** — “by, with, from, in”: cum *puellā*, “with the girl.”
            • **Vocative** — calling someone: Salvē, *Mārce*!

            Every noun belongs to one of five **declensions** (families of endings). The genitive singular in the dictionary entry tells you which one.
            """,
            tables: [TableSpec(kind: "endings", title: "all")]),
        GrammarTopic(id: "decl1", group: "Nouns", title: "First Declension", latin: "Dēclīnātiō prīma", symbol: "1.circle",
            body: "Nouns ending in **-a**, genitive **-ae**. Almost all are feminine; a few that name men’s jobs are masculine: *nauta* (sailor), *agricola* (farmer), *poēta* (poet).",
            tables: [word("puella"), word("nauta")]),
        GrammarTopic(id: "decl2", group: "Nouns", title: "Second Declension", latin: "Dēclīnātiō secunda", symbol: "2.circle",
            body: "Masculines end in **-us** or **-er**, genitive **-ī**; neuters end in **-um**. Neuter rule (true in every declension): the nominative and accusative are identical, and the plural ends in **-a**. Nouns in *-us* have a vocative in **-e** (*Mārce!*); those in *-ius* contract to **-ī** (*fīlī!*).",
            tables: [word("servus"), word("puer"), word("ager"), word("bellum")]),
        GrammarTopic(id: "decl3", group: "Nouns", title: "Third Declension", latin: "Dēclīnātiō tertia", symbol: "3.circle",
            body: "The largest family. The nominative can look like anything (*rēx, corpus, urbs, homō*), so learn the **genitive in -is** — it gives the stem: *rēx, rēgis* → stem *rēg-*.\n\n**i-stems** have genitive plural **-ium**. Neuters ending in *-e, -al, -ar* also have ablative **-ī** and plural **-ia** (*mare, marī, maria*).",
            tables: [word("rex"), word("corpus"), word("civis"), word("mare")]),
        GrammarTopic(id: "decl45", group: "Nouns", title: "Fourth & Fifth Declensions", latin: "Quārta et quīnta", symbol: "4.circle",
            body: "Fourth declension nouns end in **-us** with genitive **-ūs** (mostly masculine), or **-ū** (neuter). *Domus* (house, home) mixes 2nd and 4th forms; note *domī* “at home”, *domum* “homeward”, *domō* “from home”.\n\nFifth declension nouns end in **-ēs**, genitive **-eī** or **-ēī**: *diēs* (day), *rēs* (thing), *spēs* (hope), *fidēs* (faith).",
            tables: [word("manus"), word("cornu"), word("domus"), word("dies"), word("res")]),
        GrammarTopic(id: "adj", group: "Adjectives & Pronouns", title: "Adjectives", latin: "Adiectīva", symbol: "textformat",
            body: "Adjectives **agree** with their noun in gender, number and case — though not necessarily in ending: *agricola bonus* (a good farmer) pairs a 1st-declension noun with a 2nd-declension form, because *agricola* is masculine.\n\n**1st/2nd declension** adjectives use *-us, -a, -um*. **3rd declension** adjectives come in three shapes: *ācer, ācris, ācre*; *fortis, forte*; *fēlīx, fēlīcis*. They use ablative **-ī**, genitive plural **-ium**, neuter plural **-ia**.\n\nAdjectives usually follow their noun, except those of size and quantity: *magnum oppidum*, *multī amīcī*.",
            tables: [word("bonus"), word("pulcher"), word("fortis"), word("acer"), word("felix")]),
        GrammarTopic(id: "pron", group: "Adjectives & Pronouns", title: "Pronouns", latin: "Prōnōmina", symbol: "person.2",
            body: "Verb endings already show the subject, so *ego, tū, nōs, vōs* in the nominative add emphasis: *Ego labōrō, tū dormīs!* “*I* am working, *you’re* sleeping!”\n\n*is, ea, id* is the everyday “he, she, it”. *hic* points to something near (“this”), *ille* to something far (“that”). The relative *quī, quae, quod* takes its gender and number from the word it refers to, and its case from its own clause. *sē* and *suus* point back to the subject.",
            tables: ["ego", "tu", "is", "hic", "ille", "qui", "ipse", "sui"].map { TableSpec(kind: "pronoun", word: $0) }),
        GrammarTopic(id: "verbs", group: "Verbs", title: "Verb Basics & the Present", latin: "Verba", symbol: "bolt",
            body: "A Latin verb’s ending tells you **who** does the action, so pronouns are optional: *amō* = “I love”. The dictionary gives four **principal parts**: *amō, amāre, amāvī, amātum* — “I love, to love, I loved, loved”.\n\nThe infinitive shows the **conjugation**: *-āre* (1st), *-ēre* (2nd), *-ere* (3rd), *-īre* (4th). The present means “I love”, “I am loving” and “I do love”.",
            tables: [TableSpec(kind: "endings", title: "personal"),
                     word("amo", ["present"]), word("moneo", ["present"]), word("duco", ["present"]), word("capio", ["present"]), word("audio", ["present"])]),
        GrammarTopic(id: "impfut", group: "Verbs", title: "Imperfect & Future", latin: "Imperfectum et futūrum", symbol: "clock.arrow.circlepath",
            body: "The **imperfect** (*-ba-*) describes ongoing or repeated past action: “was loving, used to love”.\n\nThe **future** has two patterns. 1st & 2nd conjugations use **-bō, -bis, -bit**: *amābō*. 3rd & 4th use **-am, -ēs, -et**: *dūcam, audiam* — careful, *dūcēs* is “you will lead”, not present!",
            tables: [word("amo", ["imperfect", "future"]), word("duco", ["imperfect", "future"]), word("audio", ["imperfect", "future"]), word("sum", ["imperfect", "future"])]),
        GrammarTopic(id: "perfect", group: "Verbs", title: "The Perfect System", latin: "Perfectum", symbol: "checkmark.circle",
            body: "Take the **third principal part** and drop the *-ī* to get the perfect stem: *vīcī* → *vīc-*. Every verb, even irregulars, then follows the same pattern.\n\n• **Perfect** “I conquered / have conquered”: -ī, -istī, -it, -imus, -istis, -ērunt\n• **Pluperfect** “I had conquered”: -eram, -erās, -erat…\n• **Future perfect** “I will have conquered”: -erō, -eris, -erit…",
            tables: [word("vinco", ["perfect", "pluperfect", "futurePerfect"]), word("sum", ["perfect", "pluperfect", "futurePerfect"])]),
        GrammarTopic(id: "irregular", group: "Verbs", title: "Irregular Verbs", latin: "Verba anōmala", symbol: "exclamationmark.triangle",
            body: "The most common verbs are irregular in the present system. *Possum* is *pot-* + *sum*. *Volō* (want) and *nōlō* (not want) are related. *Loquor* — “I speak”, the verb this app is named for — is **deponent**: passive in form, active in meaning.",
            tables: [word("sum", ["present", "imperfect", "future"]), word("possum", ["present"]), word("eo", ["present"]),
                     word("volo", ["present"]), word("nolo", ["present"]), word("fero", ["present"]), word("loquor", ["present", "imperfect", "future"])]),
        GrammarTopic(id: "imperative", group: "Verbs", title: "Commands", latin: "Imperātīvus", symbol: "megaphone",
            body: "The singular command is usually the present stem: *amā!, monē!, audī!*, and the stem + *-e* in the 3rd conjugation: *pete!, cape!* Four verbs drop the *-e*: **dīc, dūc, fac, fer**. Add **-te** for the plural (*-ite* in the 3rd): *amāte, audīte, dūcite*.\n\nTo forbid, use **nōlī / nōlīte** + infinitive: *Nōlī timēre!* “Don’t be afraid!”",
            tables: [TableSpec(kind: "custom", title: "Commands", columns: ["Singular", "Plural"], rows: [
                ["1st", "amā", "amāte"], ["2nd", "monē", "monēte"], ["3rd", "dūc", "dūcite"], ["3rd -iō", "cape", "capite"],
                ["4th", "audī", "audīte"], ["sum", "es", "este"], ["Don’t…!", "nōlī timēre", "nōlīte timēre"],
            ])]),
        GrammarTopic(id: "preps", group: "Sentences", title: "Prepositions", latin: "Praepositiōnēs", symbol: "arrow.left.arrow.right",
            body: "Each preposition takes a fixed case. *In* and *sub* take the **accusative** for motion into/under and the **ablative** for position in/under: *in urbem* “into the city”, *in urbe* “in the city”.",
            tables: [TableSpec(kind: "custom", title: "Common prepositions", columns: ["Case", "Meaning"], rows: [
                ["ad", "acc.", "to, toward"], ["ante", "acc.", "before"], ["apud", "acc.", "at the house of, among"],
                ["inter", "acc.", "between, among"], ["per", "acc.", "through"], ["post", "acc.", "after, behind"],
                ["ā, ab", "abl.", "from, away from; by"], ["cum", "abl.", "with"], ["dē", "abl.", "down from; about"],
                ["ē, ex", "abl.", "out of, from"], ["prō", "abl.", "in front of; for"], ["sine", "abl.", "without"],
                ["in", "acc. / abl.", "into / in, on"], ["sub", "acc. / abl.", "under (motion / position)"],
            ])]),
        GrammarTopic(id: "questions", group: "Sentences", title: "Questions", latin: "Interrogātiōnēs", symbol: "questionmark.bubble",
            body: "Attach **-ne** to the first word for a neutral yes/no question: *Vidēsne?* “Do you see?” Begin with **nōnne** to expect “yes” and **num** to expect “no”.\n\nLatin has no single word for “yes” or “no”: repeat the verb (*Vidēsne? — Videō.*), or say *ita, ita vērō, sānē, certē* for yes and *minimē, nōn* for no.",
            tables: [TableSpec(kind: "endings", title: "questions")]),
        GrammarTopic(id: "numbers", group: "Sentences", title: "Numbers & Time", latin: "Numerī", symbol: "number",
            body: "Only *ūnus, duo, trēs*, the hundreds and *mīlia* decline; the rest never change. Time **when** goes in the ablative (*nocte* “at night”, *hōrā tertiā* “at the third hour”); time **how long** in the accusative (*duās hōrās* “for two hours”).",
            tables: [TableSpec(kind: "endings", title: "numbers")]),
    ]
}

struct GrammarView: View {
    @Environment(ContentStore.self) private var content

    var body: some View {
        let groups = Dictionary(grouping: GrammarTopic.all, by: \.group)
        List {
            Section {
                NavigationLink { PronunciationGuideView() } label: {
                    HStack(spacing: 14) {
                        BadgeIcon(symbol: "waveform", size: 38)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Pronunciation guide").font(.headline)
                            Text("Vowels, consonants, stress — with audio").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            ForEach(["Nouns", "Adjectives & Pronouns", "Verbs", "Sentences"], id: \.self) { group in
                Section(group) {
                    ForEach(groups[group] ?? []) { topic in
                        NavigationLink(value: topic) {
                            HStack(spacing: 14) {
                                Image(systemName: topic.symbol).foregroundStyle(Color.accentColor).frame(width: 28)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(topic.title)
                                    LatinText(topic.latin, font: .footnote).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            Section("Lesson notes") {
                ForEach(content.lessons) { lesson in
                    NavigationLink(value: lesson) {
                        Text("\(lesson.id). \(lesson.title)")
                    }
                }
            }
        }
        .navigationTitle("Grammar")
    }
}

struct GrammarTopicView: View {
    let topic: GrammarTopic
    @Environment(ContentStore.self) private var content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(topic.title).font(.largeTitle.bold())
                    LatinText(topic.latin, font: .title3).foregroundStyle(.secondary)
                }
                RichText(text: topic.body)
                ForEach(topic.tables, id: \.self) { spec in
                    ForEach(TableFactory.tables(for: spec, content: content)) { FormTableView(table: $0) }
                }
            }
            .padding()
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PronunciationGuideView: View {
    @AppStorage(SettingsKey.pronunciation) private var pronunciation = LatinPronunciation.ecclesiastical.rawValue

    private struct Sound: Identifiable {
        let letter: String
        let classical: String
        let church: String
        let example: String
        var id: String { letter }
    }

    private let vowels: [Sound] = [
        .init(letter: "a / ā", classical: "a in “idea” / a in “father”", church: "same", example: "amāta"),
        .init(letter: "e / ē", classical: "e in “pet” / ey in “they”", church: "e in “pet”", example: "tenēre"),
        .init(letter: "i / ī", classical: "i in “pit” / ee in “machine”", church: "ee in “machine”", example: "vīvit"),
        .init(letter: "o / ō", classical: "o in “off” / o in “note”", church: "o in “off”", example: "dōnō"),
        .init(letter: "u / ū", classical: "u in “put” / oo in “food”", church: "oo in “food”", example: "lūdus"),
        .init(letter: "ae", classical: "eye", church: "e in “pet”", example: "Caesar"),
        .init(letter: "oe", classical: "oy in “boy”", church: "e in “pet”", example: "poena"),
        .init(letter: "au", classical: "ow in “how”", church: "same", example: "aurum"),
    ]

    private let consonants: [Sound] = [
        .init(letter: "c", classical: "always k: Kikero", church: "ch before e, i, ae, oe: Chichero", example: "Cicerō"),
        .init(letter: "g", classical: "always hard g", church: "j before e, i: “jens”", example: "gēns"),
        .init(letter: "v", classical: "w: “weni, widi, wiki”", church: "v", example: "vēnī vīdī vīcī"),
        .init(letter: "i (consonant)", classical: "y: “yam”", church: "y", example: "iam"),
        .init(letter: "t in -ti-", classical: "t", church: "ts before a vowel: “natsio”", example: "nātiō"),
        .init(letter: "gn", classical: "ngn", church: "ny: “anyus”", example: "agnus"),
        .init(letter: "sc", classical: "sk", church: "sh before e, i", example: "scientia"),
        .init(letter: "r", classical: "rolled", church: "rolled", example: "rārus"),
        .init(letter: "h", classical: "light h", church: "silent", example: "homō"),
    ]

    var body: some View {
        List {
            Section {
                Picker("Pronunciation", selection: $pronunciation) {
                    ForEach(LatinPronunciation.allCases) { Text($0.title).tag($0.rawValue) }
                }
                .pickerStyle(.segmented)
                Text(LatinPronunciation(rawValue: pronunciation)?.detail ?? "").font(.footnote).foregroundStyle(.secondary)
            } footer: {
                Text("Tap any example to hear it in the selected style.")
            }
            Section("Vowels") { ForEach(vowels) { row($0) } }
            Section("Consonants") { ForEach(consonants) { row($0) } }
            Section("Long and short vowels") {
                Text("A macron (ā) marks a long vowel. Length changes meaning: *malum* is “evil”, *mālum* is “apple”; *liber* is “book”, *līber* is “free”. Long vowels are held about twice as long.")
                example("malum · mālum")
            }
            Section("Stress") {
                RichText(text: "• Words of two syllables stress the **first**: *A*-mō, *RŌ*-ma.\n• Longer words stress the **second-to-last** syllable if it is long (long vowel, diphthong, or followed by two consonants): a-*MĀ*-mus, pu-*EL*-la.\n• Otherwise stress falls one syllable earlier: *DO*-mi-nus, *CI*-ce-rō.\n• Latin never stresses the last syllable.")
                example("amāmus · puella · dominus · Cicerō")
            }
        }
        .navigationTitle("Pronunciation")
    }

    private func row(_ s: Sound) -> some View {
        HStack(alignment: .top, spacing: 12) {
            LatinText(s.letter, font: .title3.weight(.semibold)).frame(width: 84, alignment: .leading)
            VStack(alignment: .leading, spacing: 4) {
                Text(pronunciation == LatinPronunciation.classical.rawValue ? s.classical : (s.church == "same" ? s.classical : s.church))
                    .font(.subheadline)
                HStack(spacing: 4) {
                    LatinText(s.example, font: .subheadline.italic()).foregroundStyle(Color.accentColor)
                }
            }
            Spacer(minLength: 0)
            SpeakButton(text: s.example, size: 15)
        }
        .padding(.vertical, 2)
    }

    private func example(_ text: String) -> some View {
        HStack {
            LatinText(text, font: .body.italic()).foregroundStyle(Color.accentColor)
            Spacer()
            SpeakButton(text: text, size: 15)
        }
    }
}
