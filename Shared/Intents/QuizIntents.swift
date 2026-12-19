import AppIntents
import Foundation
import WidgetKit

/// Handles direct multiple-choice taps on Lock Screen and Home Screen widgets.
struct AnswerQuizIntent: AppIntent {
    static var title: LocalizedStringResource = "ענה על מילה"
    static var openAppWhenRun: Bool = false

    @Parameter(title: "מזהה מילה")
    var wordID: String

    @Parameter(title: "תשובה שנבחרה")
    var selectedOptionID: String

    @Parameter(title: "מילת שאלה")
    var promptText: String

    @Parameter(title: "תשובה נכונה")
    var correctAnswerText: String

    init() {
        self.wordID = ""
        self.selectedOptionID = ""
        self.promptText = ""
        self.correctAnswerText = ""
    }

    init(
        wordID: String,
        selectedOptionID: String,
        promptText: String,
        correctAnswerText: String
    ) {
        self.wordID = wordID
        self.selectedOptionID = selectedOptionID
        self.promptText = promptText
        self.correctAnswerText = correctAnswerText
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        guard !wordID.isEmpty, !selectedOptionID.isEmpty else {
            return .result()
        }

        let repository = VocabRepository.shared
        repository.reloadFromDisk()
        repository.recordAnswer(
            wordID: wordID,
            selectedOptionID: selectedOptionID,
            promptText: promptText,
            correctAnswerText: correctAnswerText,
            now: Date(),
            isWidgetAction: true
        )
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

/// Immediately advances from widget answer feedback to the next scheduled word.
struct NextQuestionIntent: AppIntent {
    static var title: LocalizedStringResource = "מילה הבאה"
    static var openAppWhenRun: Bool = false

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        let repository = VocabRepository.shared
        repository.reloadFromDisk()
        repository.advanceWidgetToNextQuestion(now: Date())
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
