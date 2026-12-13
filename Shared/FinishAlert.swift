import Foundation
import UserNotifications

enum FinishAlert {
    private static let identifier = "timer-finished"
    #if !WIDGET_EXTENSION
    private static let presenter = Presenter() // The notification center holds its delegate weakly.

    static func configure() {
        UNUserNotificationCenter.current().delegate = presenter
    }

    static func requestPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        return (try? await center.requestAuthorization(options: [.alert, .sound])) == true
    }

    #endif

    // Submit changes in control order. Reusing one identifier replaces any pending finish.
    @MainActor static func update(deadline: Date?) {
        let center = UNUserNotificationCenter.current()
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
        guard let delay = deadline?.timeIntervalSinceNow, delay > 0 else {
            center.removePendingNotificationRequests(withIdentifiers: [identifier])
            return
        }

        let content = UNMutableNotificationContent()
        content.title = "Time’s up"
        content.body = "Your sand timer has finished."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        center.add(request, withCompletionHandler: nil)
    }

    private final class Presenter: NSObject, UNUserNotificationCenterDelegate {
        func userNotificationCenter(_ center: UNUserNotificationCenter,
                                    willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
            [.banner, .sound]
        }
    }
}
