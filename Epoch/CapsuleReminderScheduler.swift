import Foundation
import UserNotifications

/// Schedules the local notification that tells the owner a sealed capsule is
/// ready to open. Nothing leaves the device.
enum CapsuleReminderScheduler {
    /// Asks for permission the first time a capsule is sealed. Declining is
    /// fine: the capsule still unlocks on its day.
    static func schedule(capsuleID: UUID, title: String, unlockDate: Date) async {
        // Capsules unlock at midnight; the reminder waits for a civil hour.
        let calendar = Calendar.autoupdatingCurrent
        guard
            let date = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: unlockDate),
            date > .now
        else { return }

        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else {
            return
        }

        let content = UNMutableNotificationContent()
        content.title = String(localized: "A capsule is ready to open")
        content.body = String(localized: "“\(title)” has come back to you.")
        content.sound = .default

        let components = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute], from: date)
        let request = UNNotificationRequest(
            identifier: capsuleID.uuidString,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        )
        try? await center.add(request)
    }

    static func cancel(capsuleID: UUID) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [capsuleID.uuidString])
        center.removeDeliveredNotifications(withIdentifiers: [capsuleID.uuidString])
    }
}
