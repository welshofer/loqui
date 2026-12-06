import SwiftUI

@main
struct LoquiApp: App {
    @State private var content = ContentStore()
    @State private var progress = ProgressStore()
    @State private var speaker = Speaker()

    init() {
        SettingsKey.registerDefaults()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(content)
                .environment(progress)
                .environment(speaker)
        }
    }
}

enum AppTab: String, Hashable, CaseIterable {
    case today, lessons, review, phrases, reader, grammar, dictionary, settings, library

    var title: String {
        switch self {
        case .today: "Today"
        case .lessons: "Lessons"
        case .review: "Review"
        case .phrases: "Phrases"
        case .reader: "Reader"
        case .grammar: "Grammar"
        case .dictionary: "Dictionary"
        case .settings: "Settings"
        case .library: "Library"
        }
    }

    var symbol: String {
        switch self {
        case .today: "sun.max.fill"
        case .lessons: "book.fill"
        case .review: "rectangle.stack.fill"
        case .phrases: "text.bubble.fill"
        case .reader: "book.pages.fill"
        case .grammar: "tablecells.fill"
        case .dictionary: "character.book.closed.fill"
        case .settings: "gearshape.fill"
        case .library: "books.vertical.fill"
        }
    }
}

struct RootView: View {
    // `-UITab lessons` at launch opens a specific tab (handy for screenshots).
    @State private var selection: AppTab = AppTab(rawValue: UserDefaults.standard.string(forKey: "UITab") ?? "") ?? .today
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(ProgressStore.self) private var progress

    var body: some View {
        TabView(selection: $selection) {
            Tab(AppTab.today.title, systemImage: AppTab.today.symbol, value: AppTab.today) {
                NavigationStack { HomeView(selection: $selection).withAppDestinations() }
            }
            Tab(AppTab.lessons.title, systemImage: AppTab.lessons.symbol, value: AppTab.lessons) {
                NavigationStack { LessonsView().withAppDestinations() }
            }
            Tab(AppTab.review.title, systemImage: AppTab.review.symbol, value: AppTab.review) {
                NavigationStack { ReviewView().withAppDestinations() }
            }
            .badge(progress.dueCardIDs().count)
            Tab(AppTab.phrases.title, systemImage: AppTab.phrases.symbol, value: AppTab.phrases) {
                NavigationStack { PhrasesView().withAppDestinations() }
            }

            if sizeClass == .compact {
                Tab(AppTab.library.title, systemImage: AppTab.library.symbol, value: AppTab.library) {
                    NavigationStack { LibraryView().withAppDestinations() }
                }
            } else {
                TabSection("Library") {
                    Tab(AppTab.reader.title, systemImage: AppTab.reader.symbol, value: AppTab.reader) {
                        NavigationStack { ReaderListView().withAppDestinations() }
                    }
                    Tab(AppTab.grammar.title, systemImage: AppTab.grammar.symbol, value: AppTab.grammar) {
                        NavigationStack { GrammarView().withAppDestinations() }
                    }
                    Tab(AppTab.dictionary.title, systemImage: AppTab.dictionary.symbol, value: AppTab.dictionary) {
                        NavigationStack { DictionaryView().withAppDestinations() }
                    }
                }
                Tab(AppTab.settings.title, systemImage: AppTab.settings.symbol, value: AppTab.settings) {
                    NavigationStack { SettingsView() }
                }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        #if DEBUG
        .modifier(DebugLaunchScreen())
        #endif
        .onChange(of: sizeClass) { _, new in
            // Keep the selection valid when the layout changes (e.g. iPad split view).
            if new == .compact, [.reader, .grammar, .dictionary, .settings].contains(selection) { selection = .library }
            if new != .compact, selection == .library { selection = .reader }
        }
    }
}

/// The fifth tab on iPhone, gathering the reference sections.
struct LibraryView: View {
    var body: some View {
        List {
            NavigationLink { ReaderListView() } label: {
                Label { row("Reader", "Stories, sayings and real Roman texts") } icon: { BadgeIcon(symbol: AppTab.reader.symbol, color: .indigo, size: 34) }
            }
            NavigationLink { GrammarView() } label: {
                Label { row("Grammar", "Pronunciation, declensions, conjugations") } icon: { BadgeIcon(symbol: AppTab.grammar.symbol, color: .teal, size: 34) }
            }
            NavigationLink { DictionaryView() } label: {
                Label { row("Dictionary", "Every word with all of its forms") } icon: { BadgeIcon(symbol: AppTab.dictionary.symbol, color: .orange, size: 34) }
            }
            NavigationLink { SettingsView() } label: {
                Label { row("Settings", "Pronunciation, voice and speed") } icon: { BadgeIcon(symbol: AppTab.settings.symbol, color: .gray, size: 34) }
            }
        }
        .navigationTitle("Library")
    }

    private func row(_ title: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.headline)
            Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}

extension View {
    func withAppDestinations() -> some View {
        navigationDestination(for: Word.self) { WordDetailView(word: $0) }
            .navigationDestination(for: Lesson.self) { LessonDetailView(lesson: $0) }
            .navigationDestination(for: Reading.self) { ReaderTextView(reading: $0) }
            .navigationDestination(for: GrammarTopic.self) { GrammarTopicView(topic: $0) }
    }
}

#if DEBUG
/// Debug builds only: `-UIScreen lesson:5`, `practice:5`, `word:rex`, `reading:gallia`, `grammar:decl3`
/// opens that screen at launch, for screenshots and quick checks.
private struct DebugLaunchScreen: ViewModifier {
    @Environment(ContentStore.self) private var content
    @Environment(ProgressStore.self) private var progress
    @State private var sheet: SheetItem?
    @State private var practice: Lesson?
    @State private var speak: Phrase?

    struct SheetItem: Identifiable {
        let id = UUID()
        let view: AnyView
    }

    func body(content view: Content) -> some View {
        view
            .task {
                if UserDefaults.standard.bool(forKey: "DemoData") {
                    progress.loadDemoData(lessonWords: Dictionary(grouping: content.words, by: \.lesson).mapValues { $0.map(\.id) })
                }
                guard let spec = UserDefaults.standard.string(forKey: "UIScreen") else { return }
                let parts = spec.split(separator: ":").map(String.init)
                guard parts.count == 2 else { return }
                let arg = parts[1]
                switch parts[0] {
                case "practice": practice = content.lesson(Int(arg) ?? 1)
                case "lesson": if let l = content.lesson(Int(arg) ?? 1) { sheet = .init(view: AnyView(LessonDetailView(lesson: l))) }
                case "word": if let w = content.wordsByID[arg] { sheet = .init(view: AnyView(WordDetailView(word: w))) }
                case "reading": if let r = content.readings.first(where: { $0.id == arg }) { sheet = .init(view: AnyView(ReaderTextView(reading: r))) }
                case "grammar": if let t = GrammarTopic.all.first(where: { $0.id == arg }) { sheet = .init(view: AnyView(GrammarTopicView(topic: t))) }
                case "review": sheet = .init(view: AnyView(ReviewView()))
                case "speak": if let p = content.phrases.first(where: { $0.id == arg }) { speak = p }
                default: break
                }
            }
            .fullScreenCover(item: $sheet) { item in
                NavigationStack { item.view.withAppDestinations() }
            }
            .fullScreenCover(item: $practice) { LessonSessionView(lesson: $0) }
            .fullScreenCover(item: $speak) { SpeakPracticeSheet(latin: $0.la, english: $0.en) }
    }
}
#endif
