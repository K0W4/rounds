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

    private static let weighInID = "weekly-weigh-in"

    /// Weekly repeating weigh-in reminder; `weekday` uses Calendar numbering (1 = Sunday … 7 = Saturday).
    static func scheduleWeighIn(enabled: Bool, weekday: Int, minutes: Int) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [weighInID])
        guard enabled, (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
        let content = UNMutableNotificationContent()
        content.title = "Pesagem da semana"
        content.body = "Suba na balança e registre no Rounds."
        content.sound = .default
        var components = DateComponents()
        components.weekday = weekday
        components.hour = minutes / 60
        components.minute = minutes % 60
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        try? await center.add(UNNotificationRequest(identifier: weighInID, content: content, trigger: trigger))
    }

    static func cancelTimerEnd() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [timerEndID])
    }
}
