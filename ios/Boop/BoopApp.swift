import SwiftUI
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
        // `-appearance light|dark|system` (review): stores the Kinézet choice as if picked on the Fiók sheet.
        if let look = UserDefaults.standard.string(forKey: "appearance").flatMap(VKAppearance.init(rawValue:)) {
            UserDefaults.standard.set(look.rawValue, forKey: VKAppearance.storageKey)
        }
        // `-look eredeti|a|b` (Living Atlas prototype, mezo-r36n9.415): stores the look before the first view;
        // `-lookSwitch YES|NO` shows or hides the floating look handle.
        if let look = UserDefaults.standard.string(forKey: "look").flatMap(VKLook.parse) {
            UserDefaults.standard.set(look.rawValue, forKey: VKLook.storageKey)
            VKLook.current = look
        }
        if let sw = UserDefaults.standard.string(forKey: "lookSwitch") {
            UserDefaults.standard.set(sw.uppercased() == "YES", forKey: "boop.lookSwitch")
        }
        // `-maLayout final|cards|fluid|bento|hybrid` (the final composition and the four earlier ones): Ma's composition in the illustrated look.
        if let layout = UserDefaults.standard.string(forKey: "maLayout").flatMap(MaLayout.parse) {
            UserDefaults.standard.set(layout.rawValue, forKey: MaLayout.storageKey)
            MaLayout.stored = layout
        }
        #if DEBUG
        // `-maScrollProbe YES`: scrolls the Ma page by itself and writes the frame times to Documents/scroll-probe.json;
        // `-maScrollProbe passive`: only listens for 45 seconds while real swipes move the page.
        if let probe = UserDefaults.standard.string(forKey: "maScrollProbe") {
            if probe == "passive" { MaScrollProbe.shared.start(passive: true) }
            else if UserDefaults.standard.bool(forKey: "maScrollProbe") { MaScrollProbe.shared.start() }
        }
        #endif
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
                #if DEBUG
                .overlay(alignment: .trailing) { LookSwitcher() }
                #endif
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
