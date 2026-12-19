import Foundation
import UserNotifications

/// Schedules smart local daily reminders for the next 7 days, skipping today if already practiced.
@MainActor
final class NotificationManager: ObservableObject {
    static let shared = NotificationManager()
    private static let identifierPrefix = "wordlock.daily.reminder."

    @Published private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined

    private init() {
        Task {
            await refreshAuthorizationStatus()
        }
    }

    func refreshAuthorizationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }

    func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        await refreshAuthorizationStatus()
        return granted
    }

    func syncDailyReminder(settings: AppSettings, practicedToday: Bool) {
        let center = UNUserNotificationCenter.current()
        let ids = (0..<7).map { "\(Self.identifierPrefix)\($0)" }
        center.removePendingNotificationRequests(withIdentifiers: ids)

        guard settings.reminderEnabled else { return }

        Task {
            let notifSettings = await center.notificationSettings()
            await MainActor.run {
                self.authorizationStatus = notifSettings.authorizationStatus
            }
            guard notifSettings.authorizationStatus == .authorized || notifSettings.authorizationStatus == .provisional else {
                return
            }

            let calendar = Calendar.current
            let now = Date()
            let startOffset = practicedToday ? 1 : 0

            for dayOffset in startOffset..<(startOffset + 7) {
                guard let targetDay = calendar.date(byAdding: .day, value: dayOffset, to: now) else { continue }
                var components = calendar.dateComponents([.year, .month, .day], from: targetDay)
                components.hour = settings.reminderHour
                components.minute = settings.reminderMinute
                components.second = 0

                guard let fireDate = calendar.date(from: components), fireDate > now else {
                    continue
                }

                let content = UNMutableNotificationContent()
                content.title = "WordLock — תזכורת תרגול יומית"
                content.body = "עוד כמה מילים באנגלית היום ישמרו על הרצף שלך!"
                content.sound = .default

                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                let request = UNNotificationRequest(
                    identifier: "\(Self.identifierPrefix)\(dayOffset - startOffset)",
                    content: content,
                    trigger: trigger
                )
                try? await center.add(request)
            }
        }
    }
}
