import Foundation
import UserNotifications

/// The RPG app's one main switch for notifications (#173, spec §4.4). It starts off: Boop keeps ringing for the same
/// reminders, and two apps ringing twice would be noise. The rest-end signal of a running workout is outside the switch.
enum NotificationSwitch {
    nonisolated static let key = "rpg.notifications.on"

    nonisolated static func isOn(_ defaults: UserDefaults = .standard) -> Bool { defaults.bool(forKey: key) }

    /// Whether a local notification with this id may be scheduled now.
    nonisolated static func allows(id: String, defaults: UserDefaults = .standard) -> Bool {
        id == RestEndSignal.notificationId || isOn(defaults)
    }

    /// Whether the reminders' alarms (AlarmKit) may be armed; the rest alarm does not ask.
    nonisolated static func allowsAlarms(defaults: UserDefaults = .standard) -> Bool { isOn(defaults) }

    /// Turning it off takes every waiting reminder off the phone, except the rest end.
    nonisolated static func set(_ on: Bool, defaults: UserDefaults = .standard) {
        defaults.set(on, forKey: key)
        guard !on, defaults === UserDefaults.standard else { return }
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let ids = requests.map(\.identifier).filter { $0 != RestEndSignal.notificationId }
            center.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }
}
