import Foundation

private final class BundleToken {}

/// Thread-safe shared repository used by both the main app and the WidgetKit extension.
final class VocabRepository {
    static let shared = VocabRepository()

    static let hourlyRotationInterval: TimeInterval = 3600
    static let feedbackDurationSeconds: TimeInterval = 3.0

    private let lock = NSLock()
    private let bundledWords: [VocabWord]
    private var store: PersistedStore

    private init() {
        self.bundledWords = VocabRepository.loadBundledWords()
        self.store = AppGroupHelper.loadStore() ?? PersistedStore()
        self.store.stats.rollOverIfNeeded()
    }

    // MARK: - Reload & Persistence

    func reloadFromDisk() {
        lock.lock()
        defer { lock.unlock() }
        if let diskStore = AppGroupHelper.loadStore() {
            store = diskStore
        }
        store.stats.rollOverIfNeeded()
    }

    private func persistLocked() {
        AppGroupHelper.saveStore(store)
    }

    // MARK: - Read Queries

    func currentStoreSnapshot() -> PersistedStore {
        lock.lock()
        defer { lock.unlock() }
        store.stats.rollOverIfNeeded()
        return store
    }

    func allWords() -> [VocabWord] {
        lock.lock()
        defer { lock.unlock() }
        return bundledWords + store.customWords
    }

    func activePool() -> [VocabWord] {
        lock.lock()
        defer { lock.unlock() }
        return activePoolLocked()
    }

    private func activePoolLocked() -> [VocabWord] {
        let combined = bundledWords + store.customWords
        let enabled = store.settings.enabledDecks
        let filtered = combined.filter { enabled.contains($0.deck) }
        return filtered.isEmpty ? combined : filtered
    }

    func nextInAppQuestion(
        filterWords: [VocabWord]? = nil,
        excluding excludedIDs: Set<String> = []
    ) -> QuizQuestion? {
        lock.lock()
        defer { lock.unlock() }
        let all = bundledWords + store.customWords
        let pool = (filterWords?.isEmpty == false) ? (filterWords ?? activePoolLocked()) : activePoolLocked()
        guard let target = SM2Engine.selectNextWord(
            from: pool,
            progressMap: store.progressByWordID,
            excluding: excludedIDs
        ) else {
            return nil
        }
        return SM2Engine.buildQuestion(
            for: target,
            pool: pool,
            allWords: all,
            directionSetting: store.settings.direction
        )
    }

    // MARK: - Answering & Widget Timeline Support

    @discardableResult
    func recordAnswer(
        wordID: String,
        selectedOptionID: String,
        promptText: String,
        correctAnswerText: String,
        now: Date = Date(),
        isWidgetAction: Bool
    ) -> QuizFeedback {
        lock.lock()
        defer { lock.unlock() }

        let isCorrect = (selectedOptionID == wordID)
        let updatedProgress = SM2Engine.applyAnswer(
            progress: store.progressByWordID[wordID],
            wordID: wordID,
            isCorrect: isCorrect,
            now: now
        )
        store.progressByWordID[wordID] = updatedProgress
        store.stats.recordAnswer(isCorrect: isCorrect, now: now)

        let feedback = QuizFeedback(
            wordID: wordID,
            prompt: promptText,
            correctAnswer: correctAnswerText,
            selectedOptionID: selectedOptionID,
            isCorrect: isCorrect,
            answeredAt: now,
            expiresAt: now.addingTimeInterval(VocabRepository.feedbackDurationSeconds)
        )

        if isWidgetAction {
            let all = bundledWords + store.customWords
            let pool = activePoolLocked()
            let nextWord = SM2Engine.selectNextWord(
                from: pool,
                progressMap: store.progressByWordID,
                excluding: [wordID],
                now: now
            )
            let queuedQuestion = nextWord.map {
                SM2Engine.buildQuestion(
                    for: $0,
                    pool: pool,
                    allWords: all,
                    directionSetting: store.settings.direction
                )
            }
            store.widgetSession.pendingFeedback = feedback
            store.widgetSession.queuedNextQuestion = queuedQuestion
        }

        persistLocked()
        return feedback
    }

    func advanceWidgetToNextQuestion(now: Date = Date()) {
        lock.lock()
        defer { lock.unlock() }

        let excluded: Set<String> = store.widgetSession.currentQuestion.map { [$0.wordID] } ?? []
        let nextQuestion = store.widgetSession.queuedNextQuestion
            ?? generateQuestionLocked(excluding: excluded, now: now)

        store.widgetSession.currentQuestion = nextQuestion
        store.widgetSession.questionCreatedAt = now
        store.widgetSession.pendingFeedback = nil
        store.widgetSession.queuedNextQuestion = nil
        persistLocked()
    }

    struct WidgetTimelinePlan {
        let activeFeedback: QuizFeedback?
        let initialQuestion: QuizQuestion?
        let hourlyQuestions: [QuizQuestion]
        let dailyAnswered: Int
        let dailyGoal: Int
        let streak: Int
    }

    func prepareWidgetTimelineQuestions(
        now: Date = Date(),
        hourlyCount: Int = 12
    ) -> WidgetTimelinePlan {
        lock.lock()
        defer { lock.unlock() }

        store.stats.rollOverIfNeeded(now: now)
        var didMutate = false

        var activeFeedback: QuizFeedback? = nil
        if let pending = store.widgetSession.pendingFeedback {
            if pending.expiresAt > now {
                activeFeedback = pending
                if store.widgetSession.queuedNextQuestion == nil {
                    store.widgetSession.queuedNextQuestion = generateQuestionLocked(
                        excluding: [pending.wordID],
                        now: now
                    )
                    didMutate = true
                }
            } else {
                // Pending feedback already expired; promote queued question to current.
                let promoted = store.widgetSession.queuedNextQuestion
                    ?? generateQuestionLocked(excluding: [pending.wordID], now: now)
                store.widgetSession.currentQuestion = promoted
                store.widgetSession.questionCreatedAt = pending.expiresAt
                store.widgetSession.pendingFeedback = nil
                store.widgetSession.queuedNextQuestion = nil
                didMutate = true
            }
        }

        let initialQuestion: QuizQuestion?
        if let feedback = activeFeedback {
            initialQuestion = store.widgetSession.queuedNextQuestion
                ?? generateQuestionLocked(excluding: [feedback.wordID], now: now)
        } else {
            let needsHourlyRefresh = store.widgetSession.currentQuestion == nil
                || now.timeIntervalSince(store.widgetSession.questionCreatedAt) >= VocabRepository.hourlyRotationInterval
                || !isQuestionValidForActiveDecksLocked(store.widgetSession.currentQuestion)

            if needsHourlyRefresh {
                let previousID: Set<String> = store.widgetSession.currentQuestion.map { [$0.wordID] } ?? []
                let fresh = generateQuestionLocked(excluding: previousID, now: now)
                store.widgetSession.currentQuestion = fresh
                store.widgetSession.questionCreatedAt = now
                didMutate = true
                initialQuestion = fresh
            } else {
                initialQuestion = store.widgetSession.currentQuestion
            }
        }

        var usedIDs: Set<String> = []
        if let initialID = initialQuestion?.wordID {
            usedIDs.insert(initialID)
        }

        let all = bundledWords + store.customWords
        let pool = activePoolLocked()
        var hourlyQuestions: [QuizQuestion] = []

        for _ in 0..<hourlyCount {
            if usedIDs.count >= pool.count {
                usedIDs.removeAll()
                if let lastID = hourlyQuestions.last?.wordID ?? initialQuestion?.wordID {
                    usedIDs.insert(lastID)
                }
            }
            if let word = SM2Engine.selectNextWord(
                from: pool,
                progressMap: store.progressByWordID,
                excluding: usedIDs,
                now: now
            ) {
                usedIDs.insert(word.id)
                hourlyQuestions.append(
                    SM2Engine.buildQuestion(
                        for: word,
                        pool: pool,
                        allWords: all,
                        directionSetting: store.settings.direction
                    )
                )
            }
        }

        if didMutate {
            persistLocked()
        }

        return WidgetTimelinePlan(
            activeFeedback: activeFeedback,
            initialQuestion: initialQuestion,
            hourlyQuestions: hourlyQuestions,
            dailyAnswered: store.stats.answeredCount,
            dailyGoal: store.settings.dailyGoal,
            streak: store.stats.currentStreak
        )
    }

    // MARK: - Word Management & Settings

    @discardableResult
    func addCustomWord(english: String, hebrew: String, example: String) -> VocabWord? {
        let cleanEnglish = english.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanHebrew = hebrew.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanExample = example.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanEnglish.isEmpty, !cleanHebrew.isEmpty else { return nil }

        lock.lock()
        defer { lock.unlock() }

        let existing = (bundledWords + store.customWords).contains {
            $0.english.caseInsensitiveCompare(cleanEnglish) == .orderedSame
        }
        guard !existing else { return nil }

        let word = VocabWord(
            id: "custom_\(UUID().uuidString.prefix(8))",
            english: cleanEnglish,
            hebrew: cleanHebrew,
            example: cleanExample,
            deck: .custom,
            isCustom: true
        )
        store.customWords.insert(word, at: 0)
        store.settings.enabledDecks.insert(.custom)
        persistLocked()
        return word
    }

    func deleteCustomWord(id: String) {
        lock.lock()
        defer { lock.unlock() }
        store.customWords.removeAll { $0.id == id }
        store.progressByWordID.removeValue(forKey: id)
        if store.widgetSession.currentQuestion?.wordID == id {
            store.widgetSession.currentQuestion = nil
        }
        persistLocked()
    }

    @discardableResult
    func importWords(fromText rawText: String) -> Int {
        let parsed = VocabRepository.parseWordPairs(from: rawText)
        guard !parsed.isEmpty else { return 0 }

        lock.lock()
        defer { lock.unlock() }

        var existingEnglish = Set((bundledWords + store.customWords).map { $0.english.lowercased() })
        var addedCount = 0

        for pair in parsed {
            let key = pair.english.lowercased()
            guard !existingEnglish.contains(key) else { continue }
            existingEnglish.insert(key)

            let word = VocabWord(
                id: "custom_\(UUID().uuidString.prefix(8))",
                english: pair.english,
                hebrew: pair.hebrew,
                example: pair.example,
                deck: .custom,
                isCustom: true
            )
            store.customWords.insert(word, at: 0)
            addedCount += 1
        }

        if addedCount > 0 {
            store.settings.enabledDecks.insert(.custom)
            persistLocked()
        }
        return addedCount
    }

    func toggleFavorite(wordID: String) {
        lock.lock()
        defer { lock.unlock() }
        var progress = store.progressByWordID[wordID] ?? WordProgress(wordID: wordID)
        progress.isFavorite.toggle()
        store.progressByWordID[wordID] = progress
        persistLocked()
    }

    func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        lock.lock()
        defer { lock.unlock() }
        let oldDirection = store.settings.direction
        let oldDecks = store.settings.enabledDecks
        mutate(&store.settings)

        if store.settings.enabledDecks.isEmpty {
            store.settings.enabledDecks = oldDecks
        }
        if store.settings.direction != oldDirection || store.settings.enabledDecks != oldDecks {
            store.widgetSession.currentQuestion = nil
            store.widgetSession.pendingFeedback = nil
            store.widgetSession.queuedNextQuestion = nil
        }
        persistLocked()
    }

    func resetAllProgress() {
        lock.lock()
        defer { lock.unlock() }
        store.progressByWordID = [:]
        store.stats = DailyStats()
        store.widgetSession = WidgetSessionState()
        persistLocked()
    }

    // MARK: - Helpers

    private func generateQuestionLocked(excluding excludedIDs: Set<String>, now: Date) -> QuizQuestion? {
        let all = bundledWords + store.customWords
        let pool = activePoolLocked()
        guard let target = SM2Engine.selectNextWord(
            from: pool,
            progressMap: store.progressByWordID,
            excluding: excludedIDs,
            now: now
        ) else {
            return nil
        }
        return SM2Engine.buildQuestion(
            for: target,
            pool: pool,
            allWords: all,
            directionSetting: store.settings.direction
        )
    }

    private func isQuestionValidForActiveDecksLocked(_ question: QuizQuestion?) -> Bool {
        guard let question else { return false }
        let poolIDs = Set(activePoolLocked().map(\.id))
        return poolIDs.contains(question.wordID)
    }

    static func parseWordPairs(from rawText: String) -> [(english: String, hebrew: String, example: String)] {
        var results: [(String, String, String)] = []
        let lines = rawText.components(separatedBy: .newlines)

        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }

            let parts: [String]
            if line.contains("\t") {
                parts = line.components(separatedBy: "\t")
            } else if line.contains(";") {
                parts = line.components(separatedBy: ";")
            } else if line.contains(",") {
                parts = line.components(separatedBy: ",")
            } else if line.contains("=") {
                parts = line.components(separatedBy: "=")
            } else if line.contains(" - ") {
                parts = line.components(separatedBy: " - ")
            } else {
                continue
            }

            guard parts.count >= 2 else { continue }
            let first = parts[0].trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "\""))
            let second = parts[1].trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "\""))
            let third = parts.count >= 3
                ? parts[2].trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "\""))
                : ""

            guard !first.isEmpty, !second.isEmpty else { continue }
            if first.lowercased() == "english" && (second.lowercased() == "hebrew" || second == "עברית") {
                continue
            }

            // Auto-detect column order if user pasted Hebrew first, English second.
            if containsHebrew(first) && !containsHebrew(second) {
                results.append((second, first, third))
            } else {
                results.append((first, second, third))
            }
        }
        return results
    }

    private static func containsHebrew(_ text: String) -> Bool {
        text.unicodeScalars.contains { $0.value >= 0x0590 && $0.value <= 0x05FF }
    }

    private static func loadBundledWords() -> [VocabWord] {
        let candidateBundles = [Bundle.main, Bundle(for: BundleToken.self)]
        for bundle in candidateBundles {
            if let url = bundle.url(forResource: "words", withExtension: "json"),
               let data = try? Data(contentsOf: url),
               let decoded = try? JSONDecoder().decode([VocabWord].self, from: data) {
                return decoded
            }
        }
        return []
    }
}
