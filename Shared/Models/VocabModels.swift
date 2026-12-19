import Foundation

/// Vocabulary category decks available in WordLock.
enum VocabDeck: String, Codable, CaseIterable, Identifiable, Hashable {
    case basic
    case daily
    case advanced
    case business
    case custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .basic:
            return "אנגלית בסיסית"
        case .daily:
            return "יומיומית ושיחות"
        case .advanced:
            return "מתקדמת / פסיכומטרי"
        case .business:
            return "עבודה והייטק"
        case .custom:
            return "מילים אישיות"
        }
    }

    var badgeLabel: String {
        switch self {
        case .basic:
            return "A1–A2"
        case .daily:
            return "B1–B2"
        case .advanced:
            return "C1–C2"
        case .business:
            return "עסקים"
        case .custom:
            return "אישי"
        }
    }

    var subtitle: String {
        switch self {
        case .basic:
            return "מילים יסודיות להתחלה בטוחה"
        case .daily:
            return "מילים שימושיות לקריאה, סדרות ושיחה"
        case .advanced:
            return "אוצר מילים גבוה ומאמרים"
        case .business:
            return "פגישות, מיילים ומונחים מקצועיים"
        case .custom:
            return "מילים שהוספת או ייבאת בעצמך"
        }
    }

    var symbolName: String {
        switch self {
        case .basic:
            return "leaf.fill"
        case .daily:
            return "bubble.left.and.bubble.right.fill"
        case .advanced:
            return "graduationcap.fill"
        case .business:
            return "briefcase.fill"
        case .custom:
            return "star.square.on.square.fill"
        }
    }

    static var builtInDecks: [VocabDeck] {
        [.basic, .daily, .advanced, .business]
    }
}

/// Direction of quiz prompts and answer options.
enum PracticeDirection: String, Codable, CaseIterable, Identifiable, Hashable {
    case enToHe
    case heToEn
    case mixed

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .enToHe:
            return "אנגלית ← עברית"
        case .heToEn:
            return "עברית ← אנגלית"
        case .mixed:
            return "מעורב (אקראי)"
        }
    }
}

/// Single vocabulary entry (either bundled or user-created).
struct VocabWord: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let english: String
    let hebrew: String
    let example: String
    let deck: VocabDeck
    let isCustom: Bool

    init(
        id: String,
        english: String,
        hebrew: String,
        example: String,
        deck: VocabDeck,
        isCustom: Bool = false
    ) {
        self.id = id
        self.english = english
        self.hebrew = hebrew
        self.example = example
        self.deck = deck
        self.isCustom = isCustom
    }

    enum CodingKeys: String, CodingKey {
        case id
        case english
        case hebrew
        case example
        case deck
        case isCustom
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        english = try container.decode(String.self, forKey: .english)
        hebrew = try container.decode(String.self, forKey: .hebrew)
        example = try container.decodeIfPresent(String.self, forKey: .example) ?? ""
        deck = try container.decode(VocabDeck.self, forKey: .deck)
        isCustom = try container.decodeIfPresent(Bool.self, forKey: .isCustom) ?? (deck == .custom)
    }
}

/// Spaced-repetition (SM-2) state and performance counters for one word.
struct WordProgress: Codable, Equatable {
    let wordID: String
    var repetitions: Int
    var intervalDays: Double
    var easeFactor: Double
    var nextReviewDate: Date
    var correctCount: Int
    var wrongCount: Int
    var lastAnsweredAt: Date?
    var isFavorite: Bool

    init(
        wordID: String,
        repetitions: Int = 0,
        intervalDays: Double = 0,
        easeFactor: Double = 2.5,
        nextReviewDate: Date = .distantPast,
        correctCount: Int = 0,
        wrongCount: Int = 0,
        lastAnsweredAt: Date? = nil,
        isFavorite: Bool = false
    ) {
        self.wordID = wordID
        self.repetitions = repetitions
        self.intervalDays = intervalDays
        self.easeFactor = easeFactor
        self.nextReviewDate = nextReviewDate
        self.correctCount = correctCount
        self.wrongCount = wrongCount
        self.lastAnsweredAt = lastAnsweredAt
        self.isFavorite = isFavorite
    }

    var isWeak: Bool {
        wrongCount > 0 && (repetitions == 0 || wrongCount >= correctCount)
    }

    var isMastered: Bool {
        repetitions >= 3 && intervalDays >= 7.0
    }
}

/// Daily practice counters and streak tracking.
struct DailyStats: Codable, Equatable {
    var dayKey: String
    var answeredCount: Int
    var correctCount: Int
    var currentStreak: Int
    var bestStreak: Int
    var lastActiveDayKey: String?
    var totalAnswered: Int
    var totalCorrect: Int

    init(
        dayKey: String = DailyStats.formatDayKey(Date()),
        answeredCount: Int = 0,
        correctCount: Int = 0,
        currentStreak: Int = 0,
        bestStreak: Int = 0,
        lastActiveDayKey: String? = nil,
        totalAnswered: Int = 0,
        totalCorrect: Int = 0
    ) {
        self.dayKey = dayKey
        self.answeredCount = answeredCount
        self.correctCount = correctCount
        self.currentStreak = currentStreak
        self.bestStreak = bestStreak
        self.lastActiveDayKey = lastActiveDayKey
        self.totalAnswered = totalAnswered
        self.totalCorrect = totalCorrect
    }

    var accuracyPercentage: Int {
        guard totalAnswered > 0 else { return 0 }
        return Int((Double(totalCorrect) / Double(totalAnswered) * 100.0).rounded())
    }

    mutating func rollOverIfNeeded(now: Date = Date()) {
        let todayKey = DailyStats.formatDayKey(now)
        guard dayKey != todayKey else { return }

        if let lastActive = lastActiveDayKey,
           let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: now) {
            let yesterdayKey = DailyStats.formatDayKey(yesterday)
            if lastActive != todayKey && lastActive != yesterdayKey {
                currentStreak = 0
            }
        }
        dayKey = todayKey
        answeredCount = 0
        correctCount = 0
    }

    mutating func recordAnswer(isCorrect: Bool, now: Date = Date()) {
        rollOverIfNeeded(now: now)
        let todayKey = DailyStats.formatDayKey(now)

        answeredCount += 1
        totalAnswered += 1
        if isCorrect {
            correctCount += 1
            totalCorrect += 1
        }

        if lastActiveDayKey != todayKey {
            if let lastActive = lastActiveDayKey,
               let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: now),
               lastActive == DailyStats.formatDayKey(yesterday) {
                currentStreak = max(1, currentStreak + 1)
            } else {
                currentStreak = 1
            }
            lastActiveDayKey = todayKey
            bestStreak = max(bestStreak, currentStreak)
        }
    }

    static func formatDayKey(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}

/// User-configurable application preferences.
struct AppSettings: Codable, Equatable {
    var enabledDecks: Set<VocabDeck>
    var direction: PracticeDirection
    var dailyGoal: Int
    var reminderEnabled: Bool
    var reminderHour: Int
    var reminderMinute: Int

    init(
        enabledDecks: Set<VocabDeck> = Set(VocabDeck.allCases),
        direction: PracticeDirection = .enToHe,
        dailyGoal: Int = 15,
        reminderEnabled: Bool = false,
        reminderHour: Int = 20,
        reminderMinute: Int = 0
    ) {
        self.enabledDecks = enabledDecks
        self.direction = direction
        self.dailyGoal = dailyGoal
        self.reminderEnabled = reminderEnabled
        self.reminderHour = reminderHour
        self.reminderMinute = reminderMinute
    }
}

/// One selectable answer choice inside a multiple-choice question.
struct QuizOption: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let text: String
}

/// Prepared multiple-choice quiz question rendered in widgets and the app.
struct QuizQuestion: Codable, Equatable {
    let wordID: String
    let prompt: String
    let correctAnswer: String
    let options: [QuizOption]
    let compactOptionIDs: [String]
    let resolvedDirection: PracticeDirection

    /// Two-option subset used for Lock Screen rectangular and small Home Screen widgets.
    var compactOptions: [QuizOption] {
        let lookup = Dictionary(uniqueKeysWithValues: options.map { ($0.id, $0) })
        let resolved = compactOptionIDs.compactMap { lookup[$0] }
        if resolved.count == 2 {
            return resolved
        }
        return Array(options.prefix(2))
    }

    static let sample = QuizQuestion(
        wordID: "adv_002",
        prompt: "Resilient",
        correctAnswer: "עמיד",
        options: [
            QuizOption(id: "adv_002", text: "עמיד"),
            QuizOption(id: "adv_026", text: "חולף"),
            QuizOption(id: "daily_005", text: "גמיש"),
            QuizOption(id: "adv_003", text: "מעשי")
        ],
        compactOptionIDs: ["adv_002", "adv_026"],
        resolvedDirection: .enToHe
    )
}

/// Ephemeral feedback state shown right after answering from a widget.
struct QuizFeedback: Codable, Equatable {
    let wordID: String
    let prompt: String
    let correctAnswer: String
    let selectedOptionID: String
    let isCorrect: Bool
    let answeredAt: Date
    let expiresAt: Date
}

/// Persistent widget session state so hourly rotation and 3-second feedback work cleanly.
struct WidgetSessionState: Codable, Equatable {
    var currentQuestion: QuizQuestion?
    var questionCreatedAt: Date
    var pendingFeedback: QuizFeedback?
    var queuedNextQuestion: QuizQuestion?

    init(
        currentQuestion: QuizQuestion? = nil,
        questionCreatedAt: Date = .distantPast,
        pendingFeedback: QuizFeedback? = nil,
        queuedNextQuestion: QuizQuestion? = nil
    ) {
        self.currentQuestion = currentQuestion
        self.questionCreatedAt = questionCreatedAt
        self.pendingFeedback = pendingFeedback
        self.queuedNextQuestion = queuedNextQuestion
    }
}

/// Root serialized state shared between the app and widget extension.
struct PersistedStore: Codable, Equatable {
    var customWords: [VocabWord]
    var progressByWordID: [String: WordProgress]
    var stats: DailyStats
    var settings: AppSettings
    var widgetSession: WidgetSessionState

    init(
        customWords: [VocabWord] = [],
        progressByWordID: [String: WordProgress] = [:],
        stats: DailyStats = DailyStats(),
        settings: AppSettings = AppSettings(),
        widgetSession: WidgetSessionState = WidgetSessionState()
    ) {
        self.customWords = customWords
        self.progressByWordID = progressByWordID
        self.stats = stats
        self.settings = settings
        self.widgetSession = widgetSession
    }
}
