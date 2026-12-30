import Capacitor
import UserNotifications

/// Notifications that the iPhone shows by itself at set times
@objc(ProTeenNotesPlugin)
public class ProTeenNotesPlugin: CAPPlugin, CAPBridgedPlugin, NotificationHandlerProtocol {
    public let identifier = "ProTeenNotesPlugin"
    public let jsName = "ProTeenNotes"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "schedule", returnType: CAPPluginReturnPromise)
    ]

    override public func load() {
        bridge?.notificationRouter.localNotificationHandler = self
    }

    /// {notes: [{at, title, text}], ask}: replaces everything planned before. Answers {allowed}.
    @objc func schedule(_ call: CAPPluginCall) {
        let notes = call.getArray("notes") as? [JSObject] ?? []
        let ask = call.getBool("ask") ?? false
        let center = UNUserNotificationCenter.current()
        Task {
            if ask { _ = try? await center.requestAuthorization(options: [.alert, .sound]) }
            let allowed = await center.notificationSettings().authorizationStatus == .authorized
            center.removeAllPendingNotificationRequests()
            for (index, note) in notes.enumerated() where allowed {
                guard let at = (note["at"] as? NSNumber)?.doubleValue, let title = note["title"] as? String else { continue }
                let wait = Date(timeIntervalSince1970: at / 1000).timeIntervalSinceNow
                guard wait > 0 else { continue }
                let content = UNMutableNotificationContent()
                content.title = title
                content.body = note["text"] as? String ?? ""
                content.sound = .default
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: "love-note-\(index)", content: content, trigger: trigger))
            }
            call.resolve(["allowed": allowed])
        }
    }

    // Also shown while the app is open
    public func willPresent(notification: UNNotification) -> UNNotificationPresentationOptions { [.banner, .list, .sound] }
    public func didReceive(response: UNNotificationResponse) {}
}
