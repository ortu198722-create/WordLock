import AppIntents
import SwiftUI
import WidgetKit

/// Compact rectangular widget displayed below the Lock Screen clock.
struct LockScreenRectangularView: View {
    let entry: WordLockTimelineEntry

    var body: some View {
        switch entry.state {
        case .question(let question):
            questionView(question)
        case .feedback(let feedback):
            feedbackView(feedback)
        case .empty:
            VStack(alignment: .leading, spacing: 4) {
                Text("WordLock")
                    .font(.system(size: 13, weight: .bold))
                Text("הפעל חבילת מילים באפליקציה")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func questionView(_ question: QuizQuestion) -> some View {
        let choices = question.compactOptions

        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Text(question.prompt)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .widgetAccentable()

                Spacer(minLength: 2)

                if entry.dailyGoal > 0 {
                    Text("\(entry.dailyAnswered)/\(entry.dailyGoal)")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            HStack(spacing: 6) {
                ForEach(choices) { option in
                    Button(
                        intent: AnswerQuizIntent(
                            wordID: question.wordID,
                            selectedOptionID: option.id,
                            promptText: question.prompt,
                            correctAnswerText: question.correctAnswer
                        )
                    ) {
                        Text(option.text)
                            .font(.system(size: 12, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.68)
                            .padding(.horizontal, 5)
                            .frame(maxWidth: .infinity, minHeight: 26)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(Color.primary.opacity(0.16))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    @ViewBuilder
    private func feedbackView(_ feedback: QuizFeedback) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: feedback.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.system(size: 13, weight: .bold))
                    .widgetAccentable()

                Text(feedback.isCorrect ? "נכון!" : "הנכון:")
                    .font(.system(size: 12, weight: .bold))
                    .lineLimit(1)

                Text(feedback.correctAnswer)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            Button(intent: NextQuestionIntent()) {
                HStack(spacing: 4) {
                    Text("הבא")
                        .font(.system(size: 12, weight: .bold))
                    Image(systemName: "arrow.left")
                        .font(.system(size: 11, weight: .bold))
                }
                .frame(maxWidth: .infinity, minHeight: 26)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color.primary.opacity(0.2))
                )
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
}
