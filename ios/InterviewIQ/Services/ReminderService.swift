import Foundation
import UserNotifications

/// "Come back and practice" reminder. It is scheduled on the phone itself: every time the member
/// uses the app the countdown restarts, so it only appears after two days away.
enum ReminderService {
    static let identifier = "com.kestechgroup.interviewiq.come-back"
    static let inactivity: TimeInterval = 2 * 24 * 60 * 60
    static let enabledKey = "practiceRemindersEnabled"

    /// On unless the member turned it off in Account. Nothing is shown without the iOS permission.
    static var isEnabled: Bool {
        get { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
    }

    static var delay: TimeInterval {
        #if DEBUG
        // Testing only: launch with `-reminderDelaySeconds 20` to see the reminder quickly.
        let override = UserDefaults.standard.double(forKey: "reminderDelaySeconds")
        if override > 0 { return override }
        #endif
        return inactivity
    }

    static func content() -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "Ready for another practice run?"
        content.body = "It's been a couple of days. Practice an interview or check your résumé against a job."
        content.sound = .default
        return content
    }

    static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// Shows the iOS permission prompt the first time; returns whether reminders can be delivered.
    @discardableResult
    static func requestPermission() async -> Bool {
        let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        if granted {
            isEnabled = true
            await restartCountdown()
        }
        return granted
    }

    /// Replaces any waiting reminder with one that fires after a full quiet period from now.
    static func restartCountdown() async {
        cancel()
        guard isEnabled, await authorizationStatus() == .authorized else { return }
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
        try? await UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: identifier, content: content(), trigger: trigger))
    }

    static func cancel() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
    }
}
