import Foundation
import SwiftUI
import WidgetKit

enum WordBankFilter: String, CaseIterable, Identifiable {
    case all
    case weak
    case favorites
    case custom
    case basic
    case daily
    case advanced
    case business

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "הכול"
        case .weak: return "חלשות"
        case .favorites: return "מועדפים"
        case .custom: return "אישיות"
        case .basic: return "בסיסי A1–A2"
        case .daily: return "יומיומי B1–B2"
        case .advanced: return "מתקדם C1–C2"
        case .business: return "עבודה והייטק"
        }
    }
}

enum InAppPracticeScope: String, CaseIterable, Identifiable {
    case activeDecks
    case weak
    case favorites

    var id: String { rawValue }

    var title: String {
        switch self {
        case .activeDecks: return "חבילות פעילות"
        case .weak: return "מילים חלשות"
        case .favorites: return "מועדפים"
        }
    }
}

@MainActor
final class AppViewModel: ObservableObject {
    @Published private(set) var store: PersistedStore
    @Published private(set) var allWords: [VocabWord]
    @Published var practiceScope: InAppPracticeScope = .activeDecks {
        didSet {
            loadNextInAppQuestion()
        }
    }
    @Published private(set) var currentQuestion: QuizQuestion?
    @Published private(set) var lastSelectedOptionID: String?
    @Published private(set) var lastAnswerCorrect: Bool?

    @Published var selectedBankFilter: WordBankFilter = .all
    @Published var searchQuery: String = ""

    private let repository = VocabRepository.shared

    init() {
        self.store = repository.currentStoreSnapshot()
        self.allWords = repository.allWords()
        loadNextInAppQuestion()
    }

    var stats: DailyStats { store.stats }
    var settings: AppSettings { store.settings }
    var progressMap: [String: WordProgress] { store.progressByWordID }

    var practicedToday: Bool {
        store.stats.answeredCount > 0
    }

    var masteredCount: Int {
        allWords.filter { store.progressByWordID[$0.id]?.isMastered == true }.count
    }

    var weakCount: Int {
        allWords.filter { store.progressByWordID[$0.id]?.isWeak == true }.count
    }

    var favoriteCount: Int {
        allWords.filter { store.progressByWordID[$0.id]?.isFavorite == true }.count
    }

    var activePoolCount: Int {
        repository.activePool().count
    }

    var appGroupDiagnostic: AppGroupHelper.ContainerResolution {
        AppGroupHelper.resolveContainer()
    }

    var filteredWords: [VocabWord] {
        let byFilter = allWords.filter { word in
            let progress = store.progressByWordID[word.id]
            switch selectedBankFilter {
            case .all: return true
            case .weak: return progress?.isWeak == true
            case .favorites: return progress?.isFavorite == true
            case .custom: return word.deck == .custom
            case .basic: return word.deck == .basic
            case .daily: return word.deck == .daily
            case .advanced: return word.deck == .advanced
            case .business: return word.deck == .business
            }
        }

        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return byFilter }

        return byFilter.filter { word in
            word.english.localizedCaseInsensitiveContains(trimmed)
                || word.hebrew.localizedCaseInsensitiveContains(trimmed)
                || word.example.localizedCaseInsensitiveContains(trimmed)
        }
    }

    func refreshFromSharedStorage() {
        repository.reloadFromDisk()
        store = repository.currentStoreSnapshot()
        allWords = repository.allWords()
        if currentQuestion == nil {
            loadNextInAppQuestion()
        }
        NotificationManager.shared.syncDailyReminder(
            settings: store.settings,
            practicedToday: practicedToday
        )
    }

    // MARK: - In-App Practice

    func loadNextInAppQuestion(excludingPrevious: Bool = false) {
        let excluded: Set<String> = excludingPrevious ? (currentQuestion.map { [$0.wordID] } ?? []) : []
        let scopedPool = wordsForPracticeScope()
        currentQuestion = repository.nextInAppQuestion(filterWords: scopedPool, excluding: excluded)
        lastSelectedOptionID = nil
        lastAnswerCorrect = nil
    }

    func submitInAppAnswer(optionID: String) {
        guard let question = currentQuestion, lastSelectedOptionID == nil else { return }

        let feedback = repository.recordAnswer(
            wordID: question.wordID,
            selectedOptionID: optionID,
            promptText: question.prompt,
            correctAnswerText: question.correctAnswer,
            now: Date(),
            isWidgetAction: false
        )

        lastSelectedOptionID = optionID
        lastAnswerCorrect = feedback.isCorrect
        store = repository.currentStoreSnapshot()
        WidgetCenter.shared.reloadAllTimelines()
        NotificationManager.shared.syncDailyReminder(
            settings: store.settings,
            practicedToday: practicedToday
        )
    }

    private func wordsForPracticeScope() -> [VocabWord]? {
        switch practiceScope {
        case .activeDecks:
            return nil
        case .weak:
            return allWords.filter { store.progressByWordID[$0.id]?.isWeak == true }
        case .favorites:
            return allWords.filter { store.progressByWordID[$0.id]?.isFavorite == true }
        }
    }

    // MARK: - Word Management

    func wordCount(for deck: VocabDeck) -> Int {
        allWords.filter { $0.deck == deck }.count
    }

    func word(forID id: String) -> VocabWord? {
        allWords.first { $0.id == id }
    }

    @discardableResult
    func addCustomWord(english: String, hebrew: String, example: String) -> Bool {
        let added = repository.addCustomWord(english: english, hebrew: hebrew, example: example) != nil
        if added {
            store = repository.currentStoreSnapshot()
            allWords = repository.allWords()
            WidgetCenter.shared.reloadAllTimelines()
        }
        return added
    }

    func deleteCustomWord(id: String) {
        repository.deleteCustomWord(id: id)
        store = repository.currentStoreSnapshot()
        allWords = repository.allWords()
        WidgetCenter.shared.reloadAllTimelines()
    }

    func importWords(fromText text: String) -> Int {
        let count = repository.importWords(fromText: text)
        if count > 0 {
            store = repository.currentStoreSnapshot()
            allWords = repository.allWords()
            WidgetCenter.shared.reloadAllTimelines()
        }
        return count
    }

    func toggleFavorite(wordID: String) {
        repository.toggleFavorite(wordID: wordID)
        store = repository.currentStoreSnapshot()
    }

    // MARK: - Settings

    func toggleDeck(_ deck: VocabDeck) {
        repository.updateSettings { settings in
            if settings.enabledDecks.contains(deck) {
                if settings.enabledDecks.count > 1 {
                    settings.enabledDecks.remove(deck)
                }
            } else {
                settings.enabledDecks.insert(deck)
            }
        }
        store = repository.currentStoreSnapshot()
        loadNextInAppQuestion()
        WidgetCenter.shared.reloadAllTimelines()
    }

    func setDirection(_ direction: PracticeDirection) {
        repository.updateSettings { $0.direction = direction }
        store = repository.currentStoreSnapshot()
        loadNextInAppQuestion()
        WidgetCenter.shared.reloadAllTimelines()
    }

    func setDailyGoal(_ goal: Int) {
        repository.updateSettings { $0.dailyGoal = max(5, min(100, goal)) }
        store = repository.currentStoreSnapshot()
        WidgetCenter.shared.reloadAllTimelines()
    }

    func setReminderEnabled(_ enabled: Bool) {
        if enabled {
            Task {
                let granted = await NotificationManager.shared.requestAuthorization()
                repository.updateSettings { $0.reminderEnabled = granted }
                store = repository.currentStoreSnapshot()
                NotificationManager.shared.syncDailyReminder(
                    settings: store.settings,
                    practicedToday: practicedToday
                )
            }
        } else {
            repository.updateSettings { $0.reminderEnabled = false }
            store = repository.currentStoreSnapshot()
            NotificationManager.shared.syncDailyReminder(
                settings: store.settings,
                practicedToday: practicedToday
            )
        }
    }

    func setReminderTime(hour: Int, minute: Int) {
        repository.updateSettings {
            $0.reminderHour = hour
            $0.reminderMinute = minute
        }
        store = repository.currentStoreSnapshot()
        NotificationManager.shared.syncDailyReminder(
            settings: store.settings,
            practicedToday: practicedToday
        )
    }

    func reloadWidgetsNow() {
        WidgetCenter.shared.reloadAllTimelines()
    }

    func resetProgress() {
        repository.resetAllProgress()
        store = repository.currentStoreSnapshot()
        loadNextInAppQuestion()
        WidgetCenter.shared.reloadAllTimelines()
        NotificationManager.shared.syncDailyReminder(
            settings: store.settings,
            practicedToday: false
        )
    }
}
