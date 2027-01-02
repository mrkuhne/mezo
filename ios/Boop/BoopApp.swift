import SwiftUI
import UserNotifications
import BoopCore
import BoopDesign

@main
struct BoopApp: App {
    @State private var session = Session()
    @UIApplicationDelegateAdaptor(BoopAppDelegate.self) private var appDelegate
    init() {
        Lagy.registerFonts()
        ReminderPresenter.install()     // the bedtime reminder also shows while Boop is open
        KeyboardDismiss.install()       // a tap outside the text closes the keyboard, on every screen
        #if DEBUG
        // Simulator review of a notification tap from a cold launch: the cover is asked for before any view exists.
        if let cold = UserDefaults.standard.string(forKey: "previewColdTap").flatMap({ RitmusCover(route: "boop://" + $0) }) {
            RitmusRouter.shared.open(cold)
        }
        // `-previewColdTap workout`: the rest-over notification's tap from a cold launch; `-previewWarmTap YES`: the
        // same tap ten seconds later, with whatever is on screen by then.
        if UserDefaults.standard.string(forKey: "previewColdTap") == "workout" {
            ReminderPresenter.shared.handleTap(route: RestEndSignal.route)
        }
        if UserDefaults.standard.bool(forKey: "previewWarmTap") {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(10))
                ReminderPresenter.shared.handleTap(route: RestEndSignal.route)
            }
        }
        #endif
    }
    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if let technique = UserDefaults.standard.string(forKey: "previewTechnique") {
                TechniquePreviewRoot(state: technique)
            } else { root }
            #else
            root
            #endif
        }
    }

    private var root: some View {
            RootView()
                .environment(session)
                // light mode (mezo-r36n9.288.27): the user's look, handed to every sheet and cover
                .vkAppearanceRoot()
                // The Lock Screen card's tap: a widget URL reaches the app without a registered scheme.
                .onOpenURL { RitmusRouter.shared.openWorkout(route: $0.absoluteString) }
                .task {
                    #if DEBUG
                    await Self.debugNotify()
                    await WorkoutActivityController.debugPreview()
                    if let p = UserDefaults.standard.string(forKey: "preview") { session.debugPreview(p); return }
                    #endif
                    await session.bootstrap()
                }
    }

    #if DEBUG
    /// Simulator review: `-previewNotify checkin|este` rings the real daily-loop reminder (through the real centre, with its
    /// route) at the next whole minute, so a tap on it can be checked, also from a cold launch.
    @MainActor private static func debugNotify() async {
        guard let route = UserDefaults.standard.string(forKey: "previewNotify") else { return }
        let center = SystemReminderCenter()
        var allowed = await center.status() == .allowed
        if !allowed { allowed = await center.request() }
        guard allowed else { return }
        // `-previewNotify rend|rendReszlet`: Atlas's own two messages as they stand on the Lock Screen, neutral or with
        // the detail (`mezo-r36n9.635.2`); they ring 8 and 10 seconds after launch (lock the simulator meanwhile).
        if route == "rend" || route == "rendReszlet" {
            let detail = route == "rendReszlet"
            let texts = [AtlasUzenetCopy.morning(detail: detail, plan: "Push nap, 18:00-kor röplabda"),
                         AtlasUzenetCopy.evening(detail: detail, goal: "Este tízkor ágyban vagyok", weighInDue: true)]
            UNUserNotificationCenter.current().removeAllDeliveredNotifications()
            // `-pRendOnly reggel|este`: only that one rings (a still of one message)
            let only = UserDefaults.standard.string(forKey: "pRendOnly")
            for (i, t) in texts.enumerated() where only == nil || (only == "reggel") == (i == 0) {
                let content = UNMutableNotificationContent()
                content.threadIdentifier = "boop.debug.rend.\(i)"   // side by side on the Lock Screen, not stacked
                content.title = t.title
                content.body = t.body
                content.sound = .default
                content.interruptionLevel = .active
                content.userInfo = ["route": i == 0 ? "boop://checkin" : "boop://este"]
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(8 + 2 * i), repeats: false)
                try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "boop.debug.rend.\(i)", content: content, trigger: trigger))
            }
            return
        }
        let soon = Date().addingTimeInterval(65)
        let c = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: soon)
        let moment = CheckInMoment.moment(at: soon)
        try? await center.scheduleOnce(
            id: "boop.debug.ritmus", on: DateComponents(year: c.year, month: c.month, day: c.day), hour: c.hour ?? 0, minute: c.minute ?? 0,
            title: route == "este" ? RitmusReminders.closeTitle : RitmusReminders.checkInTitle(moment),
            body: route == "este" ? RitmusReminders.closeBody : RitmusReminders.checkInBody, route: "boop://\(route)")
    }
    #endif
}
