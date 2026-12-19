import SwiftUI

struct DashboardView: View {
    @ObservedObject var viewModel: AppViewModel

    private var dailyProgress: Double {
        let goal = max(1, viewModel.settings.dailyGoal)
        return min(1.0, Double(viewModel.stats.answeredCount) / Double(goal))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    heroStatsCard
                    quickMetricsRow
                    practiceCard
                    activeDecksCard
                    lockScreenHintCard
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("WordLock")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if viewModel.stats.currentStreak > 0 {
                        Label("\(viewModel.stats.currentStreak) ימים", systemImage: "flame.fill")
                            .font(.subheadline.bold())
                            .foregroundStyle(.orange)
                    }
                }
            }
        }
    }

    // MARK: - Hero Stats Card

    private var heroStatsCard: some View {
        HStack(spacing: 18) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.08), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: dailyProgress)
                    .stroke(
                        Color.accentColor,
                        style: StrokeStyle(lineWidth: 10, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.35), value: dailyProgress)

                VStack(spacing: 2) {
                    Text("\(viewModel.stats.answeredCount)/\(viewModel.settings.dailyGoal)")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text("היום")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 84, height: 84)

            VStack(alignment: .leading, spacing: 6) {
                Text(dailyGoalHeadline)
                    .font(.headline)
                Text("רצף נוכחי: \(viewModel.stats.currentStreak) ימים  •  שיא: \(viewModel.stats.bestStreak)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("\(viewModel.activePoolCount) מילים פעילות לתרגול בווידג׳ט")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    private var dailyGoalHeadline: String {
        if viewModel.stats.answeredCount >= viewModel.settings.dailyGoal {
            return "היעד היומי הושלם!"
        }
        let remaining = viewModel.settings.dailyGoal - viewModel.stats.answeredCount
        return "עוד \(remaining) מילים ליעד היומי"
    }

    // MARK: - Summary Metrics

    private var quickMetricsRow: some View {
        HStack(spacing: 10) {
            metricTile(
                title: "דיוק",
                value: "\(viewModel.stats.accuracyPercentage)%",
                icon: "target",
                tint: .blue
            )
            metricTile(
                title: "שליטה",
                value: "\(viewModel.masteredCount)",
                icon: "checkmark.seal.fill",
                tint: .green
            )
            metricTile(
                title: "חלשות",
                value: "\(viewModel.weakCount)",
                icon: "exclamationmark.triangle.fill",
                tint: .orange
            )
        }
    }

    private func metricTile(title: String, value: String, icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: icon)
                    .font(.subheadline)
                    .foregroundStyle(tint)
                Spacer()
            }
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .monospacedDigit()
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    // MARK: - In-App Quick Practice Card

    private var practiceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("תרגול מהיר")
                    .font(.headline)
                Spacer()
                Picker("מיקוד", selection: $viewModel.practiceScope) {
                    ForEach(InAppPracticeScope.allCases) { scope in
                        Text(scope.title).tag(scope)
                    }
                }
                .pickerStyle(.menu)
            }

            if let question = viewModel.currentQuestion {
                let word = viewModel.word(forID: question.wordID)
                let isFavorite = viewModel.progressMap[question.wordID]?.isFavorite == true

                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(question.prompt)
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                        if let deck = word?.deck {
                            Text("\(deck.displayName) • \(deck.badgeLabel)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer()

                    Button {
                        viewModel.toggleFavorite(wordID: question.wordID)
                    } label: {
                        Image(systemName: isFavorite ? "star.fill" : "star")
                            .font(.title3)
                            .foregroundStyle(isFavorite ? .yellow : .secondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 4)

                VStack(spacing: 8) {
                    ForEach(question.options) { option in
                        optionButton(option, question: question)
                    }
                }

                if viewModel.lastSelectedOptionID != nil {
                    if let example = word?.example, !example.isEmpty {
                        Text("״\(example)״")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .padding(.top, 2)
                    }

                    Button {
                        viewModel.loadNextInAppQuestion(excludingPrevious: true)
                    } label: {
                        HStack {
                            Text("למילה הבאה")
                                .font(.subheadline.bold())
                            Image(systemName: "arrow.left")
                                .font(.subheadline.bold())
                        }
                        .frame(maxWidth: .infinity, minHeight: 42)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color.accentColor)
                        )
                        .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                }
            } else {
                Text(emptyScopeMessage)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 20)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    private var emptyScopeMessage: String {
        switch viewModel.practiceScope {
        case .weak:
            return "אין עדיין מילים חלשות — כל הכבוד!"
        case .favorites:
            return "עדיין לא סימנת מילים במועדפים."
        case .activeDecks:
            return "הפעל לפחות חבילת מילים אחת בהגדרות."
        }
    }

    private func optionButton(_ option: QuizOption, question: QuizQuestion) -> some View {
        let selectedID = viewModel.lastSelectedOptionID
        let hasAnswered = selectedID != nil
        let isCorrectOption = option.id == question.wordID
        let isSelectedOption = option.id == selectedID

        let backgroundColor: Color
        let borderColor: Color
        if !hasAnswered {
            backgroundColor = Color(.tertiarySystemGroupedBackground)
            borderColor = Color.clear
        } else if isCorrectOption {
            backgroundColor = Color.green.opacity(0.18)
            borderColor = Color.green
        } else if isSelectedOption {
            backgroundColor = Color.red.opacity(0.18)
            borderColor = Color.red
        } else {
            backgroundColor = Color(.tertiarySystemGroupedBackground).opacity(0.6)
            borderColor = Color.clear
        }

        return Button {
            viewModel.submitInAppAnswer(optionID: option.id)
        } label: {
            HStack {
                Text(option.text)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                Spacer()
                if hasAnswered && isCorrectOption {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else if hasAnswered && isSelectedOption {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.red)
                }
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(backgroundColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(borderColor, lineWidth: 1.5)
                    )
            )
        }
        .buttonStyle(.plain)
        .disabled(hasAnswered)
    }

    // MARK: - Active Decks Strip

    private var activeDecksCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("חבילות פעילות")
                .font(.headline)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(VocabDeck.allCases) { deck in
                        let isEnabled = viewModel.settings.enabledDecks.contains(deck)
                        let count = viewModel.wordCount(for: deck)
                        if deck != .custom || count > 0 {
                            Button {
                                viewModel.toggleDeck(deck)
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: deck.symbolName)
                                        .font(.caption)
                                    Text("\(deck.displayName) (\(count))")
                                        .font(.caption.weight(.semibold))
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(
                                    Capsule()
                                        .fill(isEnabled ? Color.accentColor : Color(.tertiarySystemGroupedBackground))
                                )
                                .foregroundStyle(isEnabled ? .white : .primary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    // MARK: - Lock Screen Setup Hint

    private var lockScreenHintCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "lock.iphone")
                .font(.title2)
                .foregroundStyle(Color.accentColor)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                Text("הוספה למסך הנעילה")
                    .font(.subheadline.bold())
                Text("לחיצה ארוכה על מסך הנעילה ← התאמה אישית ← הוספת ווידג׳ט מתחת לשעה (או מעליה) ← בחירה ב-WordLock.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }
}
