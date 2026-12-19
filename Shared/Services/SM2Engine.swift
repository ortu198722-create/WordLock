import Foundation

/// Pure SM-2 spaced-repetition scheduler and multiple-choice question builder.
enum SM2Engine {
    static let minimumEaseFactor: Double = 1.3
    static let wrongRetryDelaySeconds: TimeInterval = 300 // 5 minutes
    static let secondsPerDay: TimeInterval = 86_400

    static func applyAnswer(
        progress: WordProgress?,
        wordID: String,
        isCorrect: Bool,
        now: Date = Date()
    ) -> WordProgress {
        var updated = progress ?? WordProgress(wordID: wordID)

        if isCorrect {
            switch updated.repetitions {
            case 0:
                updated.intervalDays = 1.0
            case 1:
                updated.intervalDays = 3.0
            default:
                updated.intervalDays = max(1.0, updated.intervalDays * updated.easeFactor)
            }
            updated.repetitions += 1
            updated.easeFactor = max(minimumEaseFactor, updated.easeFactor + 0.1)
            updated.nextReviewDate = now.addingTimeInterval(updated.intervalDays * secondsPerDay)
            updated.correctCount += 1
        } else {
            updated.repetitions = 0
            updated.intervalDays = wrongRetryDelaySeconds / secondsPerDay
            updated.easeFactor = max(minimumEaseFactor, updated.easeFactor - 0.2)
            updated.nextReviewDate = now.addingTimeInterval(wrongRetryDelaySeconds)
            updated.wrongCount += 1
        }

        updated.lastAnsweredAt = now
        return updated
    }

    static func selectNextWord(
        from pool: [VocabWord],
        progressMap: [String: WordProgress],
        excluding excludedIDs: Set<String> = [],
        now: Date = Date()
    ) -> VocabWord? {
        guard !pool.isEmpty else { return nil }

        let candidates = pool.filter { !excludedIDs.contains($0.id) }
        let activePool = candidates.isEmpty ? pool : candidates

        // Priority 1: Due review words (previously seen and due now), slight randomization among top 3.
        let dueWords = activePool
            .filter { word in
                guard let progress = progressMap[word.id],
                      progress.lastAnsweredAt != nil else {
                    return false
                }
                return progress.nextReviewDate <= now
            }
            .sorted { lhs, rhs in
                let lhsDate = progressMap[lhs.id]?.nextReviewDate ?? .distantPast
                let rhsDate = progressMap[rhs.id]?.nextReviewDate ?? .distantPast
                return lhsDate < rhsDate
            }

        if !dueWords.isEmpty {
            let topSlice = Array(dueWords.prefix(3))
            return topSlice.randomElement()
        }

        // Priority 2: Unseen words.
        let unseenWords = activePool.filter { progressMap[$0.id]?.lastAnsweredAt == nil }
        if let pickedUnseen = unseenWords.randomElement() {
            return pickedUnseen
        }

        // Priority 3: Earliest upcoming review word so practice is always available.
        let sortedFuture = activePool.sorted { lhs, rhs in
            let lhsDate = progressMap[lhs.id]?.nextReviewDate ?? .distantPast
            let rhsDate = progressMap[rhs.id]?.nextReviewDate ?? .distantPast
            return lhsDate < rhsDate
        }
        return Array(sortedFuture.prefix(3)).randomElement() ?? activePool.randomElement()
    }

    static func buildQuestion(
        for target: VocabWord,
        pool: [VocabWord],
        allWords: [VocabWord],
        directionSetting: PracticeDirection
    ) -> QuizQuestion {
        let resolvedDirection: PracticeDirection
        switch directionSetting {
        case .enToHe:
            resolvedDirection = .enToHe
        case .heToEn:
            resolvedDirection = .heToEn
        case .mixed:
            resolvedDirection = Bool.random() ? .enToHe : .heToEn
        }

        let prompt = resolvedDirection == .enToHe ? target.english : target.hebrew
        let correctAnswer = resolvedDirection == .enToHe ? target.hebrew : target.english

        let sameDeckCandidates = pool.filter { $0.id != target.id && $0.deck == target.deck }.shuffled()
        let poolCandidates = pool.filter { $0.id != target.id && $0.deck != target.deck }.shuffled()
        let fallbackCandidates = allWords.filter { $0.id != target.id }.shuffled()
        let orderedCandidates = sameDeckCandidates + poolCandidates + fallbackCandidates

        var distractors: [QuizOption] = []
        var usedTexts: Set<String> = [normalizedAnswer(correctAnswer)]

        for candidate in orderedCandidates {
            let candidateText = resolvedDirection == .enToHe ? candidate.hebrew : candidate.english
            let key = normalizedAnswer(candidateText)
            guard !key.isEmpty, !usedTexts.contains(key) else { continue }

            usedTexts.insert(key)
            distractors.append(QuizOption(id: candidate.id, text: candidateText))
            if distractors.count == 3 {
                break
            }
        }

        let correctOption = QuizOption(id: target.id, text: correctAnswer)
        let fullOptions = ([correctOption] + distractors).shuffled()

        let compactDistractor = distractors.first
        let compactPair = ([correctOption] + (compactDistractor.map { [$0] } ?? [])).shuffled()

        return QuizQuestion(
            wordID: target.id,
            prompt: prompt,
            correctAnswer: correctAnswer,
            options: fullOptions,
            compactOptionIDs: compactPair.map(\.id),
            resolvedDirection: resolvedDirection
        )
    }

    private static func normalizedAnswer(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
