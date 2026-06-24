import Foundation
import UserNotifications
import CoreData

// Local notifications only — scheduled on-device, no server. We mirror the current
// task list into pending notifications: clear everything, then re-add one per task
// that is due soon, overdue, or seasonal.
enum Notifications {

    static let categoryID = "TASK"

    static func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    // Register interactive actions + the delegate. Call once at launch.
    static func configure() {
        let done = UNNotificationAction(identifier: "MARK_DONE", title: "Mark done", options: [])
        let snooze = UNNotificationAction(identifier: "SNOOZE", title: "Remind me tomorrow", options: [])
        let cat = UNNotificationCategory(identifier: categoryID, actions: [done, snooze],
                                         intentIdentifiers: [], options: [])
        let center = UNUserNotificationCenter.current()
        center.setNotificationCategories([cat])
        center.delegate = NotificationDelegate.shared
    }

    static func sync(tasks: [MaintenanceTask]) {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .authorized ||
                  settings.authorizationStatus == .provisional else { return }

            center.removeAllPendingNotificationRequests()
            for task in tasks {
                guard let (fire, overdue) = fireDate(for: task) else { continue }
                let content = UNMutableNotificationContent()
                content.title = "🏠 \(task.title)"
                content.body = bodyText(for: task, overdue: overdue)
                content.sound = .default
                content.categoryIdentifier = categoryID

                let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                let req = UNNotificationRequest(identifier: task.notifID, content: content, trigger: trigger)
                center.add(req)
            }
        }
    }

    /// When to fire, and whether it's an overdue nudge. nil if nothing to schedule.
    private static func fireDate(for task: MaintenanceTask) -> (Date, Bool)? {
        let cal = Calendar.current
        if task.isScheduled, let due = task.nextDue {
            let at9 = cal.date(bySettingHour: 9, minute: 0, second: 0, of: due) ?? due
            if at9 > Date() { return (at9, false) }
            // Overdue → nudge again tomorrow morning.
            return (nextMorning(), true)
        }
        if !task.isScheduled, let season = task.season, let s = seasonStart(season) {
            return (s, false)
        }
        return nil
    }

    private static func nextMorning() -> Date {
        let cal = Calendar.current
        let tomorrow = cal.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        return cal.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow) ?? tomorrow
    }

    private static func seasonStart(_ season: Season) -> Date? {
        let cal = Calendar.current
        let month: Int
        switch season {
        case .spring: month = 3
        case .summer: month = 6
        case .fall:   month = 9
        case .winter: month = 12
        }
        let year = cal.component(.year, from: Date())
        var comps = DateComponents()
        comps.month = month; comps.day = 1; comps.hour = 9
        for y in [year, year + 1] {
            comps.year = y
            if let d = cal.date(from: comps), d > Date() { return d }
        }
        return nil
    }

    private static func bodyText(for task: MaintenanceTask, overdue: Bool) -> String {
        let prefix = overdue ? "Still overdue — " : ""
        if let a = task.asset { return "\(prefix)\(a.name). Mark done or snooze." }
        return "\(prefix)Mark done or snooze."
    }
}

// Handles notification taps and the Mark done / Snooze actions.
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()

    // Show banners even when the app is in the foreground.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let notifID = response.notification.request.identifier
        switch response.actionIdentifier {
        case "MARK_DONE":
            markDone(notifID: notifID)
        case "SNOOZE":
            snooze(from: response.notification.request)
        default:
            break
        }
        completionHandler()
    }

    private func markDone(notifID: String) {
        let ctx = PersistenceController.shared.viewContext
        let req = MaintenanceTask.fetchRequest()
        req.predicate = NSPredicate(format: "notifID == %@", notifID)
        req.fetchLimit = 1
        if let task = try? ctx.fetch(req).first {
            task.markDone(context: ctx)
            PersistenceController.shared.save()
        }
    }

    private func snooze(from request: UNNotificationRequest) {
        let content = request.content.mutableCopy() as? UNMutableNotificationContent ?? UNMutableNotificationContent()
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 24 * 60 * 60, repeats: false)
        let req = UNNotificationRequest(identifier: "snooze-" + request.identifier, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(req)
    }
}
