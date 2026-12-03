import Foundation
import Testing
@testable import Rpg

/// #173: every notification of the RPG app sits behind one main switch that starts off; the rest-end signal of a
/// running workout always rings.
@MainActor struct NotificationSwitchTests {
    private func defaults() -> UserDefaults { UserDefaults(suiteName: "notif-\(UUID().uuidString)")! }

    @Test func testOffByDefaultRestEndStillScheduled() {
        let d = defaults()
        #expect(!NotificationSwitch.isOn(d))
        #expect(NotificationSwitch.allows(id: RestEndSignal.notificationId, defaults: d))
        #expect(!NotificationSwitch.allows(id: ReminderScheduler.prefix + "abc.2026-12-03", defaults: d))
        #expect(!NotificationSwitch.allows(id: RitmusReminders.idPrefix + "checkin", defaults: d))
        #expect(!NotificationSwitch.allows(id: BedtimeReminder.id, defaults: d))
        #expect(!NotificationSwitch.allowsAlarms(defaults: d))
    }

    @Test func onLetsEveryReminderThrough() {
        let d = defaults()
        NotificationSwitch.set(true, defaults: d)
        #expect(NotificationSwitch.allows(id: ReminderScheduler.prefix + "abc.2026-12-03", defaults: d))
        #expect(NotificationSwitch.allows(id: BedtimeReminder.id, defaults: d))
        #expect(NotificationSwitch.allowsAlarms(defaults: d))
    }
}
