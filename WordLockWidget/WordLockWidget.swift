import SwiftUI
import WidgetKit

enum WordLockEntryState {
    case question(QuizQuestion)
    case feedback(QuizFeedback)
    case empty
}

struct WordLockTimelineEntry: TimelineEntry {
    let date: Date
    let state: WordLockEntryState
    let dailyAnswered: Int
    let dailyGoal: Int
    let streak: Int
}

struct WordLockTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> WordLockTimelineEntry {
        WordLockTimelineEntry(
            date: Date(),
            state: .question(.sample),
            dailyAnswered: 6,
            dailyGoal: 15,
            streak: 3
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (WordLockTimelineEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
            return
        }

        let repository = VocabRepository.shared
        repository.reloadFromDisk()
        let plan = repository.prepareWidgetTimelineQuestions(now: Date(), hourlyCount: 1)

        let state: WordLockEntryState
        if let feedback = plan.activeFeedback {
            state = .feedback(feedback)
        } else if let question = plan.initialQuestion {
            state = .question(question)
        } else {
            state = .empty
        }

        completion(
            WordLockTimelineEntry(
                date: Date(),
                state: state,
                dailyAnswered: plan.dailyAnswered,
                dailyGoal: plan.dailyGoal,
                streak: plan.streak
            )
        )
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WordLockTimelineEntry>) -> Void) {
        let now = Date()
        let repository = VocabRepository.shared
        repository.reloadFromDisk()
        let plan = repository.prepareWidgetTimelineQuestions(now: now, hourlyCount: 12)

        var entries: [WordLockTimelineEntry] = []
        let baseDateForHourly: Date

        if let feedback = plan.activeFeedback {
            entries.append(
                WordLockTimelineEntry(
                    date: now,
                    state: .feedback(feedback),
                    dailyAnswered: plan.dailyAnswered,
                    dailyGoal: plan.dailyGoal,
                    streak: plan.streak
                )
            )
            baseDateForHourly = feedback.expiresAt
            if let nextQuestion = plan.initialQuestion {
                entries.append(
                    WordLockTimelineEntry(
                        date: feedback.expiresAt,
                        state: .question(nextQuestion),
                        dailyAnswered: plan.dailyAnswered,
                        dailyGoal: plan.dailyGoal,
                        streak: plan.streak
                    )
                )
            }
        } else {
            baseDateForHourly = now
            if let initial = plan.initialQuestion {
                entries.append(
                    WordLockTimelineEntry(
                        date: now,
                        state: .question(initial),
                        dailyAnswered: plan.dailyAnswered,
                        dailyGoal: plan.dailyGoal,
                        streak: plan.streak
                    )
                )
            }
        }

        for (offsetIndex, hourlyQuestion) in plan.hourlyQuestions.enumerated() {
            let entryDate = baseDateForHourly.addingTimeInterval(
                VocabRepository.hourlyRotationInterval * Double(offsetIndex + 1)
            )
            entries.append(
                WordLockTimelineEntry(
                    date: entryDate,
                    state: .question(hourlyQuestion),
                    dailyAnswered: plan.dailyAnswered,
                    dailyGoal: plan.dailyGoal,
                    streak: plan.streak
                )
            )
        }

        if entries.isEmpty {
            entries.append(
                WordLockTimelineEntry(
                    date: now,
                    state: .empty,
                    dailyAnswered: plan.dailyAnswered,
                    dailyGoal: plan.dailyGoal,
                    streak: plan.streak
                )
            )
        }

        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct WordLockQuizEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: WordLockTimelineEntry

    var body: some View {
        Group {
            switch family {
            case .accessoryRectangular:
                LockScreenRectangularView(entry: entry)
            case .accessoryInline:
                LockScreenInlineView(entry: entry)
            case .systemSmall:
                HomeScreenSmallView(entry: entry)
            case .systemMedium:
                HomeScreenMediumView(entry: entry)
            default:
                HomeScreenMediumView(entry: entry)
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .containerBackground(for: .widget) {
            switch family {
            case .accessoryRectangular, .accessoryInline:
                Color.clear
            default:
                Color(.secondarySystemGroupedBackground)
            }
        }
    }
}

struct WordLockQuizWidget: Widget {
    let kind: String = "WordLockQuizWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: WordLockTimelineProvider()) { entry in
            WordLockQuizEntryView(entry: entry)
        }
        .configurationDisplayName("WordLock - תרגול אנגלית")
        .description("תרגול אוצר מילים אינטראקטיבי ישירות ממסך הנעילה ומסך הבית.")
        .supportedFamilies([
            .accessoryRectangular,
            .accessoryInline,
            .systemSmall,
            .systemMedium
        ])
    }
}
