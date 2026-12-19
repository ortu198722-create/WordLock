import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Small Home Screen Widget (2 Interactive Options)

struct HomeScreenSmallView: View {
    let entry: WordLockTimelineEntry

    var body: some View {
        switch entry.state {
        case .question(let question):
            questionBody(question)
        case .feedback(let feedback):
            feedbackBody(feedback)
        case .empty:
            VStack(spacing: 6) {
                Image(systemName: "books.vertical.fill")
                    .font(.title3)
                    .foregroundStyle(Color.accentColor)
                Text("הפעל חבילת מילים באפליקציה")
                    .font(.caption)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private func questionBody(_ question: QuizQuestion) -> some View {
        let choices = question.compactOptions

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("WordLock")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if entry.streak > 0 {
                    Label("\(entry.streak)", systemImage: "flame.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.orange)
                }
            }

            Text(question.prompt)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .frame(maxWidth: .infinity, alignment: .leading)

            Spacer(minLength: 0)

            VStack(spacing: 6) {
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
                            .font(.system(size: 13, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .padding(.horizontal, 8)
                            .frame(maxWidth: .infinity, minHeight: 30)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(Color.accentColor.opacity(0.14))
                            )
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private func feedbackBody(_ feedback: QuizFeedback) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 5) {
                Image(systemName: feedback.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(feedback.isCorrect ? .green : .red)
                Text(feedback.isCorrect ? "נכון!" : "טעות")
                    .font(.subheadline.bold())
                    .foregroundStyle(feedback.isCorrect ? .green : .red)
            }

            Text(feedback.prompt)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Text(feedback.correctAnswer)
                .font(.system(size: 16, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Spacer(minLength: 0)

            Button(intent: NextQuestionIntent()) {
                Label("הבא", systemImage: "arrow.left")
                    .font(.system(size: 13, weight: .bold))
                    .frame(maxWidth: .infinity, minHeight: 30)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(Color.accentColor)
                    )
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Medium Home Screen Widget (Up to 4 Interactive Options + Daily Progress)

struct HomeScreenMediumView: View {
    let entry: WordLockTimelineEntry

    private var progressFraction: Double {
        guard entry.dailyGoal > 0 else { return 0 }
        return min(1.0, Double(entry.dailyAnswered) / Double(entry.dailyGoal))
    }

    var body: some View {
        switch entry.state {
        case .question(let question):
            questionBody(question)
        case .feedback(let feedback):
            feedbackBody(feedback)
        case .empty:
            HStack(spacing: 12) {
                Image(systemName: "books.vertical.fill")
                    .font(.title)
                    .foregroundStyle(Color.accentColor)
                Text("אין מילים זמינות כרגע. הפעל חבילת מילים בהגדרות WordLock.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private func questionBody(_ question: QuizQuestion) -> some View {
        let columns = [
            GridItem(.flexible(), spacing: 8),
            GridItem(.flexible(), spacing: 8)
        ]

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(question.prompt)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Spacer()

                if entry.streak > 0 {
                    Label("\(entry.streak)", systemImage: "flame.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.orange)
                }

                Text("\(entry.dailyAnswered)/\(entry.dailyGoal)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.08))
                    Capsule()
                        .fill(Color.accentColor)
                        .frame(width: max(4, geo.size.width * progressFraction))
                }
            }
            .frame(height: 4)

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(question.options.prefix(4)) { option in
                    Button(
                        intent: AnswerQuizIntent(
                            wordID: question.wordID,
                            selectedOptionID: option.id,
                            promptText: question.prompt,
                            correctAnswerText: question.correctAnswer
                        )
                    ) {
                        Text(option.text)
                            .font(.system(size: 13, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .padding(.horizontal, 8)
                            .frame(maxWidth: .infinity, minHeight: 34)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Color.accentColor.opacity(0.13))
                            )
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private func feedbackBody(_ feedback: QuizFeedback) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: feedback.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(feedback.isCorrect ? .green : .red)
                    Text(feedback.isCorrect ? "תשובה נכונה!" : "לא הפעם")
                        .font(.headline)
                        .foregroundStyle(feedback.isCorrect ? .green : .red)
                }

                Spacer()

                Text("\(entry.dailyAnswered)/\(entry.dailyGoal) היום")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                Text(feedback.prompt)
                    .font(.title3.bold())
                    .lineLimit(1)
                Text("=")
                    .foregroundStyle(.secondary)
                Text(feedback.correctAnswer)
                    .font(.title3.bold())
                    .foregroundStyle(Color.accentColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            Spacer(minLength: 0)

            Button(intent: NextQuestionIntent()) {
                HStack(spacing: 6) {
                    Text("למילה הבאה")
                        .font(.subheadline.bold())
                    Image(systemName: "arrow.left")
                        .font(.subheadline.bold())
                }
                .frame(maxWidth: .infinity, minHeight: 36)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.accentColor)
                )
                .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
        }
    }
}
