import Foundation
import Observation

struct CardState: Codable, Hashable {
    var ease: Double = 2.5
    var interval: Double = 0      // days
    var reps = 0
    var lapses = 0
    var due: Date = .now
    var added: Date = .now
}

enum Grade: Int, CaseIterable, Identifiable {
    case again, hard, good, easy
    var id: Int { rawValue }
    var title: String {
        switch self {
        case .again: "Again"
        case .hard: "Hard"
        case .good: "Good"
        case .easy: "Easy"
        }
    }
}

/// A small SM-2 style spaced-repetition scheduler.
enum SRS {
    static func schedule(_ card: CardState, _ grade: Grade, now: Date = .now) -> CardState {
        var c = card
        switch grade {
        case .again:
            c.lapses += 1
            c.reps = 0
            c.interval = 0
            c.ease = max(1.3, c.ease - 0.2)
            c.due = now.addingTimeInterval(10 * 60)
            return c
        case .hard:
            c.interval = max(1, c.interval * 1.2)
            c.ease = max(1.3, c.ease - 0.15)
        case .good:
            c.interval = c.reps == 0 ? 1 : (c.reps == 1 ? 3 : c.interval * c.ease)
        case .easy:
            c.interval = c.reps == 0 ? 4 : max(4, c.interval * c.ease * 1.3)
            c.ease += 0.15
        }
        c.reps += 1
        c.due = now.addingTimeInterval(c.interval * 86_400)
        return c
    }

    static func intervalLabel(_ card: CardState, _ grade: Grade) -> String {
        let next = schedule(card, grade)
        let seconds = next.due.timeIntervalSinceNow
        if seconds < 3_600 { return "\(max(1, Int(seconds / 60)))m" }
        let days = seconds / 86_400
        if days < 1.5 { return "1d" }
        if days < 30 { return "\(Int(days.rounded()))d" }
        if days < 365 { return "\(Int((days / 30).rounded()))mo" }
        return String(format: "%.1fy", days / 365)
    }
}

struct ProgressData: Codable {
    var lessonScores: [Int: Int] = [:]
    var cards: [String: CardState] = [:]
    var xp = 0
    var dailyXP: [String: Int] = [:]
    var spokenCount = 0
}

@Observable
final class ProgressStore {
    private(set) var data: ProgressData
    @ObservationIgnored private let url: URL

    init(fileName: String = "progress.json") {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent(fileName)
        if let raw = try? Data(contentsOf: url), let decoded = try? JSONDecoder().decode(ProgressData.self, from: raw) {
            data = decoded
        } else {
            data = ProgressData()
        }
    }

    private func save() {
        guard let raw = try? JSONEncoder().encode(data) else { return }
        try? raw.write(to: url, options: .atomic)
    }

    static func dayKey(_ date: Date = .now) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    // MARK: XP & streak

    func addXP(_ amount: Int) {
        guard amount > 0 else { return }
        data.xp += amount
        data.dailyXP[Self.dayKey(), default: 0] += amount
        save()
    }

    var todayXP: Int { data.dailyXP[Self.dayKey()] ?? 0 }

    var streak: Int {
        var day = Date.now
        var count = 0
        if data.dailyXP[Self.dayKey(day)] == nil {
            day = Calendar.current.date(byAdding: .day, value: -1, to: day) ?? day
        }
        while data.dailyXP[Self.dayKey(day)] != nil {
            count += 1
            day = Calendar.current.date(byAdding: .day, value: -1, to: day) ?? day
        }
        return count
    }

    func xp(onDaysAgo n: Int) -> Int {
        let day = Calendar.current.date(byAdding: .day, value: -n, to: .now) ?? .now
        return data.dailyXP[Self.dayKey(day)] ?? 0
    }

    // MARK: Lessons

    func score(for lesson: Int) -> Int? { data.lessonScores[lesson] }
    func isComplete(_ lesson: Int) -> Bool { data.lessonScores[lesson] != nil }

    func completeLesson(_ lesson: Int, score: Int, wordIDs: [String], xp: Int) {
        data.lessonScores[lesson] = max(score, data.lessonScores[lesson] ?? 0)
        for id in wordIDs where data.cards[id] == nil {
            data.cards[id] = CardState()
        }
        addXP(xp)   // saves
    }

    func nextLesson(in lessons: [Lesson]) -> Lesson? {
        lessons.first { !isComplete($0.id) }
    }

    // MARK: Review cards

    func isInReview(_ wordID: String) -> Bool { data.cards[wordID] != nil }

    func addToReview(_ wordID: String) {
        guard data.cards[wordID] == nil else { return }
        data.cards[wordID] = CardState()
        save()
    }

    func removeFromReview(_ wordID: String) {
        data.cards[wordID] = nil
        save()
    }

    func card(_ wordID: String) -> CardState? { data.cards[wordID] }

    func dueCardIDs(now: Date = .now) -> [String] {
        data.cards.filter { $0.value.due <= now }
            .sorted { $0.value.due < $1.value.due }
            .map(\.key)
    }

    var nextDueDate: Date? { data.cards.values.map(\.due).min() }

    var matureCount: Int { data.cards.values.filter { $0.interval >= 21 }.count }

    func review(_ wordID: String, grade: Grade) {
        guard let card = data.cards[wordID] else { return }
        data.cards[wordID] = SRS.schedule(card, grade)
        data.xp += 2
        data.dailyXP[Self.dayKey(), default: 0] += 2
        save()
    }

    func recordSpoken(xp: Int) {
        data.spokenCount += 1
        addXP(xp)
    }

    func resetAll() {
        data = ProgressData()
        save()
    }

    #if DEBUG
    /// Sample progress for App Store screenshots (`-DemoData YES`). Not saved.
    func loadDemoData(lessonWords: [Int: [String]]) {
        var d = ProgressData()
        for lesson in 1...6 { d.lessonScores[lesson] = [100, 92, 96, 88, 100, 94][lesson - 1] }
        let pattern = [30, 45, 30, 60, 35, 30, 50, 40, 30, 55, 30, 45, 0]
        for (daysAgo, xp) in pattern.enumerated() where xp > 0 || daysAgo == 0 {
            let day = Calendar.current.date(byAdding: .day, value: -daysAgo, to: .now) ?? .now
            d.dailyXP[Self.dayKey(day)] = daysAgo == 0 ? 20 : xp
        }
        d.dailyXP.removeValue(forKey: Self.dayKey(Calendar.current.date(byAdding: .day, value: -12, to: .now) ?? .now))
        var n = 0
        for lesson in 1...6 {
            for id in lessonWords[lesson] ?? [] {
                var card = CardState()
                card.reps = 2
                card.interval = Double(3 + n % 9)
                card.due = n % 4 == 0 ? Date.now.addingTimeInterval(-3_600) : Date.now.addingTimeInterval(Double(1 + n % 9) * 86_400)
                d.cards[id] = card
                n += 1
            }
        }
        d.xp = d.dailyXP.values.reduce(0, +) + 640
        d.spokenCount = 48
        data = d
    }
    #endif
}
