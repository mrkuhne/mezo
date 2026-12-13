import Foundation
import BoopCore
import Observation
import UserNotifications

// MARK: - The notification centre, behind a seam (tests use a fake)

/// What the system allows for Boop's notifications.
enum ReminderPermission: Equatable, Sendable { case notDetermined, allowed, denied }

/// The few things the bedtime reminder needs from the notification centre.
protocol ReminderCenter: Sendable {
    func status() async -> ReminderPermission
    /// Shows the system prompt; true = allowed.
    func request() async -> Bool
    /// A notification every day at hour:minute (replaces the one with the same id).
    func schedule(id: String, hour: Int, minute: Int, title: String, body: String) async throws
    /// A one-time notification on that calendar day (replaces the one with the same id). `route` is what a tap opens
    /// (`RitmusCover` route name). The daily loop's reminders use it: a repeating clock time cannot skip a day that is done.
    /// No default: every centre decides what a dated request means.
    func scheduleOnce(id: String, on day: DateComponents, hour: Int, minute: Int, title: String, body: String, route: String) async throws
    /// A one-time notification at an exact moment (second precision — a rest end is not on a minute). The default falls
    /// back to the minute-precision `scheduleOnce`; the system centre overrides it.
    func scheduleAt(id: String, fireAt: Date, title: String, body: String, route: String) async throws
    func cancel(id: String)
    /// Whether a request with this id is still waiting to ring.
    func isPending(id: String) async -> Bool
    /// The ids of the waiting requests that start with `prefix` (the daily loop clears and re-adds its whole family).
    func pendingIds(withPrefix prefix: String) async -> [String]
    /// Takes already delivered notifications with these ids out of the notification centre.
    func removeDelivered(ids: [String])
    /// Takes every delivered notification whose id starts with `prefix` out of the notification centre (sign-out: the
    /// next user must not see the previous one's reminders).
    func removeDelivered(withPrefix prefix: String)
}

extension ReminderCenter {
    func removeDelivered(withPrefix prefix: String) {}

    func scheduleAt(id: String, fireAt: Date, title: String, body: String, route: String) async throws {
        let c = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireAt)
        try await scheduleOnce(id: id, on: c, hour: c.hour ?? 0, minute: c.minute ?? 0, title: title, body: body, route: route)
    }
}

/// The real centre: local notifications, no server.
struct SystemReminderCenter: ReminderCenter {
    func status() async -> ReminderPermission {
        switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
        case .notDetermined: .notDetermined
        case .denied: .denied
        default: .allowed
        }
    }

    func request() async -> Bool {
        #if DEBUG
        // Simulator review (`-preview …`): never raise the system prompt over a screenshot.
        if UserDefaults.standard.string(forKey: "preview") != nil { return false }
        #endif
        return (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    func schedule(id: String, hour: Int, minute: Int, title: String, body: String) async throws {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(identifier: id, content: content, trigger: Self.trigger(hour: hour, minute: minute))
        try await NotificationQueue.add(request)
    }

    func scheduleOnce(id: String, on day: DateComponents, hour: Int, minute: Int, title: String, body: String, route: String) async throws {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default                // no badge: a quiet nudge
        content.userInfo = ["route": route]
        // Boop's own reminders (`boop.rem.…`): the Kész / 10 perc múlva buttons and the occurrence they act on.
        if let key = Self.reminderKey(id: id, day: day, route: route) {
            content.categoryIdentifier = ReminderPresenter.category
            content.userInfo["key"] = key
        }
        var when = DateComponents(year: day.year, month: day.month, day: day.day, hour: hour, minute: minute)
        when.calendar = .current
        let request = UNNotificationRequest(identifier: id, content: content,
                                            trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: false))
        try await NotificationQueue.add(request)
    }

    func scheduleAt(id: String, fireAt: Date, title: String, body: String, route: String) async throws {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = ["route": route]
        let request = UNNotificationRequest(identifier: id, content: content,
                                            trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(1, fireAt.timeIntervalSinceNow), repeats: false))
        try await NotificationQueue.add(request)
    }

    /// `<uuid>|<yyyy-MM-dd>` for `boop.rem.<uuid>.<day>` and `boop.rem.snooze.<uuid>` (the snooze takes the day it is set
    /// for); nil for every other id.
    static func reminderKey(id: String, day: DateComponents, route: String = "") -> String? {
        guard id.hasPrefix(ReminderScheduler.prefix) else { return nil }
        var rest = String(id.dropFirst(ReminderScheduler.prefix.count))
        if rest.hasPrefix("snooze.") {
            // a snooze acts on the occurrence it came from, carried in the route
            if let carried = ReminderActions.key(inRoute: route) { return carried }
            rest = String(rest.dropFirst("snooze.".count))
        }
        guard rest.count >= 36, let uuid = UUID(uuidString: String(rest.prefix(36))) else { return nil }
        let tail = rest.dropFirst(36).dropFirst()
        let ymd = tail.count == 10 ? String(tail)
            : String(format: "%04d-%02d-%02d", day.year ?? 0, day.month ?? 0, day.day ?? 0)
        return "\(uuid.uuidString)|\(ymd)"
    }

    /// A repeating local clock time: crossing midnight and DST need no date arithmetic, and it holds after a relaunch.
    static func trigger(hour: Int, minute: Int) -> UNCalendarNotificationTrigger {
        UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: hour, minute: minute), repeats: true)
    }

    func cancel(id: String) {
        NotificationQueue.removePending(ids: [id])
    }

    func isPending(id: String) async -> Bool {
        await UNUserNotificationCenter.current().pendingNotificationRequests().contains { $0.identifier == id }
    }

    func pendingIds(withPrefix prefix: String) async -> [String] {
        await UNUserNotificationCenter.current().pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
    }

    func removeDelivered(ids: [String]) {
        NotificationQueue.removeDelivered(ids: ids)
    }

    func removeDelivered(withPrefix prefix: String) {
        Task {
            let center = UNUserNotificationCenter.current()
            let ids = await center.deliveredNotifications().map(\.request.identifier).filter { $0.hasPrefix(prefix) }
            if !ids.isEmpty { NotificationQueue.removeDelivered(ids: ids) }
        }
    }
}

/// The notification centre's removals are synchronous XPC round trips. Called on the main actor, a stalled
/// notification service froze the whole app at launch (mezo-r36n9.441: `RestEndSignal.apply` → `cancel`, on a
/// freshly booted simulator). Removals and adds go through one serial queue instead: nothing on the UI path waits,
/// and a cancel still lands before the add that follows it with the same id.
enum NotificationQueue {
    private static let queue = DispatchQueue(label: "boop.notifications", qos: .utility)

    static func add(_ request: UNNotificationRequest) async throws {
        nonisolated(unsafe) let request = request   // immutable once built; the system copies it into the XPC message
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, Error>) in
            queue.async {
                UNUserNotificationCenter.current().add(request) { error in
                    if let error { done.resume(throwing: error) } else { done.resume() }
                }
            }
        }
    }

    static func removePending(ids: [String]) {
        queue.async { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids) }
    }

    static func removeDelivered(ids: [String]) {
        queue.async { UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ids) }
    }
}

/// Boop's notification delegate, installed once at launch (`BoopApp`; the centre holds it weakly, so this one lives for
/// the process): the bedtime reminder shows while Boop is open, the daily loop's reminders stay quiet there (Ma already
/// offers the check-in / the close), and a tap on a daily-loop reminder opens its cover through the shared router.
final class ReminderPresenter: NSObject, UNUserNotificationCenterDelegate, Sendable {
    static let shared = ReminderPresenter()
    static let foregroundOptions: UNNotificationPresentationOptions = [.banner, .sound]

    /// The category Boop's own reminders carry, and its two buttons (neither opens the app).
    static let category = "boop.rem"
    static let doneAction = "done", snoozeAction = "snooze"

    static func install() {
        let center = UNUserNotificationCenter.current()
        center.delegate = shared
        center.setNotificationCategories([UNNotificationCategory(
            identifier: category,
            actions: [UNNotificationAction(identifier: doneAction, title: "Kész", options: []),
                      UNNotificationAction(identifier: snoozeAction, title: "10 perc múlva", options: [])],
            intentIdentifiers: [], options: [])])
    }

    /// What to show while the app is open: nothing for the daily loop's reminders, a banner for the rest.
    static func presentation(for id: String) -> UNNotificationPresentationOptions {
        // the workout player on screen shows the rest countdown itself
        id.hasPrefix(RitmusReminders.idPrefix) || id == RestEndSignal.notificationId ? [] : foregroundOptions
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions { Self.presentation(for: notification.request.identifier) }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let content = response.notification.request.content
        let key = content.userInfo["key"] as? String
        switch response.actionIdentifier {
        case UNNotificationDefaultActionIdentifier:
            // A meal-draft push from the server carries only its job id (mezo-r36n9.303): it opens the Kaja page.
            await handleTap(route: content.userInfo["route"] as? String
                            ?? (content.userInfo["jobId"] != nil ? MealJobWatcher.notificationRoute : nil))
        case Self.doneAction:
            if let key { await ReminderActions.done(key: key) }
        case Self.snoozeAction:
            if let key, let id = ReminderActions.reminderId(ofKey: key) {
                await ReminderActions.snooze(reminderId: id, key: key, title: content.title, store: ReminderActions.currentStore(),
                                             center: SystemReminderCenter(), now: Date())
            }
        default: break
        }
    }

    /// A tap on the notification body: a daily-loop route opens its cover. On a cold launch the router holds it until
    /// the shell appears and presents it.
    @MainActor func handleTap(route: String?) {
        guard let route else { return }
        if route == MealJobWatcher.notificationRoute { RitmusRouter.shared.go(.room(RoomEntry(.fuel))) }
        else if let cover = RitmusCover(route: route) { RitmusRouter.shared.open(cover) }
        else if RitmusRouter.shared.openWorkout(route: route) {}
        else if let chain = SzokasReminders.chainKey(route: route) { RitmusRouter.shared.openSzokasok(chain) }
        // Évad and Emlékeztetők are hidden (`mezo-r36n9.288.3`): a late tap on their notification opens nothing
        else if route == WeeklyReviewReminder.route { if !HiddenAreas.isHidden(HiddenArea.evad) { RitmusRouter.shared.openReview() } }
        else if ReminderRoute(route: route) != nil { if !HiddenAreas.isHidden(.emlekeztetok) { RitmusRouter.shared.openReminders() } }
    }
}

// MARK: - When it rings (pure)

/// The reminder rings half an hour before the bedtime target ("HH:mm", local). A target after midnight belongs to the
/// night that closes the day, so "00:15" rings at 23:45 the evening before.
enum BedtimeTime {
    static let lead = 30

    static func trigger(for target: String, lead: Int = lead) -> (hour: Int, minute: Int)? {
        let p = target.split(separator: ":")
        guard p.count == 2, let h = Int(p[0]), let m = Int(p[1]), (0..<24).contains(h), (0..<60).contains(m) else { return nil }
        let t = ((h * 60 + m - lead) % 1440 + 1440) % 1440
        return (t / 60, t % 60)
    }

    /// "22:15" for a 22:45 target.
    static func label(for target: String, lead: Int = lead) -> String? {
        trigger(for: target, lead: lead).map { String(format: "%02d:%02d", $0.hour, $0.minute) }
    }
}

// MARK: - The reminder

/// The words around the reminder.
enum BedtimeText {
    static let off = "Lefekvés-emlékeztető kikapcsolva"
    static let denied = "Rendben, nem zavarlak. Ha mégis kéred, a Beállításokban engedélyezd a Boop értesítéseit."
    static let noTarget = "Még nincs lefekvési célod, így nem tudok időben szólni."
    static let settings = "Beállítások"
    static let failed = "Most nem sikerült beállítani, próbáld újra egy kicsit később."
    static let title = "Fél óra múlva lefekvés"
    /// The title for a configured lead ("Fél óra" at the default 30).
    static func title(lead: Int) -> String { lead == BedtimeTime.lead ? title : "\(lead) perc múlva lefekvés" }
    static let body = "Tedd le a telefont, és kezdd a levezetést. Holnap hálás leszel érte."
    static func on(_ time: String) -> String { "Emlékeztetlek \(time)-kor" }
}

/// What a tap answers: the toast, and whether it carries a "Beállítások" button (notifications denied).
struct ReminderReply: Equatable {
    let text: String
    var opensSettings = false
}

/// The Alvás pill while the reminder is on.
func reminderPillTitle(_ time: String) -> String { BedtimeText.on(time) }

/// Alvás's bedtime reminder (spec §5.1a): the first tap asks for permission, then a local notification rings every
/// evening half an hour before the bedtime target; a second tap turns it off. The on/off state and the clock time
/// are kept across launches, and a new target moves the reminder with it.
///
/// A brief without a target keeps the reminder on the **last known target** (stored with the state): the user asked
/// to be reminded, and a brief that momentarily has no target (still learning, a missing plan) is no reason to go
/// quiet. It is re-derived from that target, never from a bare stored time.
@MainActor @Observable
final class BedtimeReminder {
    static let id = "boop.bedtime"
    private static let onKey = "bedtimeReminder.on", timeKey = "bedtimeReminder.time", targetKey = "bedtimeReminder.target"

    private(set) var isOn: Bool
    /// The clock time it rings, "22:15".
    private(set) var time: String?
    /// The bedtime it counts back from (the last one a brief gave).
    @ObservationIgnored private var target: String?
    /// A tap is being handled (the permission prompt may be up): further taps are ignored.
    @ObservationIgnored private var busy = false
    /// A refresh asked for while one was running (a setting changed mid-way): the running one goes round once more.
    @ObservationIgnored private var rerun: (target: String?, asked: Bool) = (nil, false)
    @ObservationIgnored private let center: ReminderCenter
    @ObservationIgnored private let defaults: UserDefaults
    /// The built-in reminder settings (on/off and lead come from here) and where a change is written back.
    @ObservationIgnored private let settings: () -> BoopReminderSettings
    @ObservationIgnored private let saveSettings: (BoopReminderSettings) -> Void
    /// Whether the signed-in user's store exists; without one the old UserDefaults on/off still rules.
    @ObservationIgnored private let hasStore: () -> Bool

    init(center: ReminderCenter = SystemReminderCenter(), defaults: UserDefaults = .standard,
         settings: @escaping () -> BoopReminderSettings = { MainActor.assumeIsolated { ReminderHub.store?.file.builtIn ?? BoopReminderSettings() } },
         saveSettings: @escaping (BoopReminderSettings) -> Void = { s in MainActor.assumeIsolated { ReminderHub.store?.setBuiltIn(s) } },
         hasStore: @escaping () -> Bool = { MainActor.assumeIsolated { ReminderHub.store != nil } }) {
        self.center = center
        self.defaults = defaults
        self.settings = settings
        self.saveSettings = saveSettings
        self.hasStore = hasStore
        time = defaults.string(forKey: Self.timeKey)
        // with a store the settings' bedtimeEnabled is the single source of truth
        isOn = hasStore() ? settings().bedtimeEnabled : defaults.bool(forKey: Self.onKey)
        target = defaults.string(forKey: Self.targetKey)
        migrateLegacy()
        if hasStore() { isOn = settings().bedtimeEnabled }
    }

    /// One-time migration: the old on/off key moves into the settings once a store exists (true turns it on; false/absent leaves it off).
    private func migrateLegacy() {
        guard hasStore(), defaults.object(forKey: Self.onKey) != nil else { return }
        if defaults.bool(forKey: Self.onKey) {
            var s = settings()
            s.bedtimeEnabled = true
            saveSettings(s)
        }
        defaults.removeObject(forKey: Self.onKey)
    }

    /// The pill or the card was tapped. Returns the toast to show; nil = ignored (the previous tap is still running).
    func toggle(target: String?) async -> ReminderReply? {
        guard !busy else { return nil }
        busy = true
        defer { busy = false }
        migrateLegacy()
        if hasStore() { isOn = settings().bedtimeEnabled }
        if isOn {
            center.cancel(id: Self.id)
            set(on: false, time: nil, target: nil)
            return ReminderReply(text: BedtimeText.off)
        }
        guard let target = target ?? self.target, let label = BedtimeTime.label(for: target, lead: settings().bedtimeMinutesBefore) else {
            return ReminderReply(text: BedtimeText.noTarget)
        }
        switch await center.status() {
        case .denied: return ReminderReply(text: BedtimeText.denied, opensSettings: true)
        case .notDetermined: if !(await center.request()) { return ReminderReply(text: BedtimeText.denied, opensSettings: true) }
        case .allowed: break
        }
        guard await schedule(target) else { return ReminderReply(text: BedtimeText.failed) }
        set(on: true, time: label, target: target)
        return ReminderReply(text: BedtimeText.on(label))
    }

    /// On launch and with every brief: follow a changed target (none = keep the last known one), put back a request
    /// the system dropped, and turn off if notifications were withdrawn in Settings.
    func refresh(target: String?) async {
        migrateLegacy()
        guard !busy else { rerun = (target, true); return }
        busy = true
        defer { busy = false }
        var target = target
        while true {
            await refreshOnce(target: target)
            guard rerun.asked else { return }
            target = rerun.target
            rerun = (nil, false)
        }
    }

    private func refreshOnce(target: String?) async {
        if hasStore() {
            // the settings decide: off cancels, on (re)schedules from the target below
            if !settings().bedtimeEnabled {
                if isOn || time != nil { center.cancel(id: Self.id) }
                set(on: false, time: nil, target: nil)
                return
            }
            isOn = true
        } else if !isOn {
            return
        }
        if await center.status() != .allowed { set(on: false, time: nil, target: nil); return }
        guard let target = target ?? self.target, let label = BedtimeTime.label(for: target, lead: settings().bedtimeMinutesBefore) else {
            // on, but nothing to count back from: it cannot ring honestly
            center.cancel(id: Self.id)
            set(on: false, time: nil, target: nil)
            return
        }
        if label == time, target == self.target, await center.isPending(id: Self.id) { return }
        if await schedule(target) { set(on: true, time: label, target: target) }
    }

    private func schedule(_ target: String) async -> Bool {
        guard let t = BedtimeTime.trigger(for: target, lead: settings().bedtimeMinutesBefore) else { return false }
        do {
            try await center.schedule(id: Self.id, hour: t.hour, minute: t.minute, title: BedtimeText.title(lead: settings().bedtimeMinutesBefore), body: BedtimeText.body)
            return true
        } catch { return false }
    }

    private func set(on: Bool, time: String?, target: String?) {
        isOn = on
        self.time = time
        self.target = target
        if hasStore() {
            var s = settings()
            if s.bedtimeEnabled != on { s.bedtimeEnabled = on; saveSettings(s) }
        } else {
            defaults.set(on, forKey: Self.onKey)
        }
        defaults.set(time, forKey: Self.timeKey)
        defaults.set(target, forKey: Self.targetKey)
    }
}
