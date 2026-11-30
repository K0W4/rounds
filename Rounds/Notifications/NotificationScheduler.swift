import Foundation
import UserNotifications

/// Local notification at the end of a running timer, so a backgrounded app still says it's over.
/// No delegate: while the app is in the foreground the notification is not shown (the screen cues cover it).
@MainActor
enum NotificationScheduler {
    private static let timerEndID = "timer-end"

    static func scheduleTimerEnd(at endDate: Date) async {
        let center = UNUserNotificationCenter.current()
        // First call shows the permission prompt; later calls return the saved answer.
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true,
              !Task.isCancelled else { return }
        let interval = endDate.timeIntervalSinceNow
        guard interval > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = "Tempo!"
        content.body = "Treino terminado. Abra o Rounds pra salvar."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        try? await center.add(UNNotificationRequest(identifier: timerEndID, content: content, trigger: trigger))
    }

    static func cancelTimerEnd() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [timerEndID])
    }
}
