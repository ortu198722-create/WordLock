import SwiftUI

struct SettingsView: View {
    @ObservedObject var viewModel: AppViewModel
    @ObservedObject private var notificationManager = NotificationManager.shared
    @State private var showingResetAlert = false

    private var reminderTimeBinding: Binding<Date> {
        Binding(
            get: {
                var components = DateComponents()
                components.hour = viewModel.settings.reminderHour
                components.minute = viewModel.settings.reminderMinute
                return Calendar.current.date(from: components) ?? Date()
            },
            set: { newDate in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                viewModel.setReminderTime(hour: parts.hour ?? 20, minute: parts.minute ?? 0)
            }
        )
    }

    private var reminderEnabledBinding: Binding<Bool> {
        Binding(
            get: { viewModel.settings.reminderEnabled },
            set: { viewModel.setReminderEnabled($0) }
        )
    }

    private var directionBinding: Binding<PracticeDirection> {
        Binding(
            get: { viewModel.settings.direction },
            set: { viewModel.setDirection($0) }
        )
    }

    private var dailyGoalBinding: Binding<Int> {
        Binding(
            get: { viewModel.settings.dailyGoal },
            set: { viewModel.setDailyGoal($0) }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("חבילות מילים פעילות") {
                    ForEach(VocabDeck.allCases) { deck in
                        let count = viewModel.wordCount(for: deck)
                        if deck != .custom || count > 0 {
                            Toggle(
                                isOn: Binding(
                                    get: { viewModel.settings.enabledDecks.contains(deck) },
                                    set: { _ in viewModel.toggleDeck(deck) }
                                )
                            ) {
                                HStack(spacing: 10) {
                                    Image(systemName: deck.symbolName)
                                        .foregroundStyle(Color.accentColor)
                                        .frame(width: 22)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(deck.displayName) (\(count))")
                                            .font(.body)
                                        Text(deck.subtitle)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }

                Section("הגדרות תרגול") {
                    Picker("כיוון תרגול", selection: directionBinding) {
                        ForEach(PracticeDirection.allCases) { direction in
                            Text(direction.displayName).tag(direction)
                        }
                    }

                    Stepper(value: dailyGoalBinding, in: 5...100, step: 5) {
                        HStack {
                            Text("יעד יומי")
                            Spacer()
                            Text("\(viewModel.settings.dailyGoal) מילים")
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                }

                Section("תזכורת יומית") {
                    Toggle("התראה אם לא תרגלתי היום", isOn: reminderEnabledBinding)

                    if viewModel.settings.reminderEnabled {
                        DatePicker(
                            "שעת התזכורת",
                            selection: reminderTimeBinding,
                            displayedComponents: .hourAndMinute
                        )
                    }

                    if notificationManager.authorizationStatus == .denied {
                        Text("הרשאת ההתראות כבויה בהגדרות האייפון. ניתן להפעיל אותה תחת הגדרות ← WordLock ← התראות.")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }

                Section("ווידג׳ט וסנכרון") {
                    Button {
                        viewModel.reloadWidgetsNow()
                    } label: {
                        Label("רענן ווידג׳ט עכשיו", systemImage: "arrow.clockwise")
                    }

                    let diag = viewModel.appGroupDiagnostic
                    HStack {
                        Text("מצב סנכרון (App Group)")
                        Spacer()
                        Text(diag.isSharedAppGroup ? "מחובר" : "מקומי בלבד")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(diag.isSharedAppGroup ? .green : .orange)
                    }

                    Text("מזהה: \(diag.groupID)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Section("נתונים") {
                    Button(role: .destructive) {
                        showingResetAlert = true
                    } label: {
                        Text("איפוס התקדמות וסטטיסטיקות")
                    }
                }
            }
            .navigationTitle("הגדרות")
            .alert("איפוס התקדמות?", isPresented: $showingResetAlert) {
                Button("ביטול", role: .cancel) {}
                Button("איפוס", role: .destructive) {
                    viewModel.resetProgress()
                }
            } message: {
                Text("פעולה זו תאפס את הרצף היומי, הסטטיסטיקות ותזמון החזרות. המילים האישיות שלך יישמרו.")
            }
        }
    }
}
