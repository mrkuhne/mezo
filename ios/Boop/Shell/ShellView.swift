import SwiftUI
import BoopCore
import BoopDesign

/// Tells the home screen that a page has a room (a domain drill-down) open over it.
private struct SetRoomOpenKey: EnvironmentKey { static let defaultValue: @MainActor @Sendable (Bool) -> Void = { _ in } }
extension EnvironmentValues {
    var setRoomOpen: @MainActor @Sendable (Bool) -> Void {
        get { self[SetRoomOpenKey.self] }
        set { self[SetRoomOpenKey.self] = newValue }
    }
}

/// The app's frame since the barless home (`mezo-r36n9.196`, decision #134): the home ring is the only root, every
/// room opens from it, and there is no bottom bar any more — the floating „+" lives on the ring. The capture, account
/// and daily-loop presentations are hung here, at page level (boop-ios.md §9).
struct ShellView: View {
    let me: Me
    /// The pre-barless place key: read once on launch (an old „Napló" lands in Nap › Napok, „Boop" in the chat,
    /// „Évad" in its room), then cleared — the ring is always where the app opens.
    @SceneStorage("tab") private var tabKey = ""
    @State private var capturing = false
    @State private var account = false
    /// The daily loop's full-screen covers (B3): Ma's rows, the lens pill, "+" and the notifications ask for them.
    @State private var router = RitmusRouter.shared
    /// The cover the "+" sheet asked for; it opens once the sheet has gone (two presentations never overlap).
    @State private var coverAfterCapture: RitmusCover?
    /// The Emlékeztetők page asked for while a sheet was up (the "+" sheet's Emlékeztető door, a reminder's notification
    /// tapped): it opens after that sheet has gone.
    @State private var reminderPageAfterSheet = false
    /// The weekly review asked for while a sheet was up: it opens after that sheet has gone.
    @State private var reviewAfterSheet = false
    /// The review's week, fixed when it opens: a redraw after Monday midnight must not swap the flow for „closed".
    @State private var reviewWindow: EvadReviewWindow?
    /// The meal composer the "+" sheet asked for (opens once the sheet has gone), and the one on screen.
    @State private var mealAfterCapture: MealStart?
    @State private var meal: MealStart?
    /// The meal sheet after a save from the global „+" (mezo-r36n9.240, spec §5.4).
    @State private var moment = MealMomentModel()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The cash expense sheet the "+" sheet asked for (opens once that sheet has gone), and whether it is up.
    @State private var penzAfterCapture = false
    @State private var penzCapture = false
    /// The quick log's own sheet the "+" sheet asked for (opens once that sheet has gone), and the one on screen.
    @State private var quickAfterCapture: QuickLog?
    @State private var quick: QuickLog?
    @Environment(SportStore.self) private var sportStore: SportStore?
    /// Simulator review: `-previewOpen megvolt` opens the Megvolt sheet for yesterday's preview template day (DEBUG).
    @State private var previewMegvolt = false
    /// Simulator review: `-previewOpen naploDay` opens yesterday's Napló day sheet from the shell (DEBUG).
    @State private var previewNaploDay = false
    /// The area the "+" sheet asked to open ("Edzés indítása"): the ring opens that room once the sheet is gone.
    @State private var areaAfterCapture: Hue?
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    /// The day's brief: Boop's own goals and the bedtime target for the close.
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(\.trainClient) private var train
    @Environment(PenzStore.self) private var penz: PenzStore?
    @State private var toast: String?
    /// The „Új kinézet" switch (`PCLook`): with it on, the „+" panel, the quick loggers and the account sheet open in
    /// Porcelán (Átépítés 1 · Keret, `mezo-r36n9.421.10`). Read here so a flip takes effect at once.
    @AppStorage(PCLook.key) private var newLook = false
    /// The Porcelán page in view (the shell's own key), for the DEBUG lent-hue variant of the account sheet.
    @SceneStorage("ptab") private var ptab = PCTab.ma.rawValue
    private var porcelain: Bool { newLook && PorcelanLook.on }

    /// What a pick asks for. From the "+" sheet it waits until that sheet is gone (two presentations never overlap);
    /// from a page (the home screen's quick doors) it opens at once.
    private func handle(_ pick: CapturePick, afterSheet: Bool) {
        // a hidden area's door never opens anything (spec §8, `mezo-r36n9.288.3`)
        guard !HiddenAreas.isHidden(pick) else { return }
        if afterSheet {
            switch pick {
            case .cover(let cover): coverAfterCapture = cover
            case .meal: mealAfterCapture = pick.mealStart
            case .penzExpense: penzAfterCapture = true
            case .quick(let kind): quickAfterCapture = kind
            case .area(let hue): areaAfterCapture = hue
            case .reminder: reminderPageAfterSheet = true
            }
        } else {
            switch pick {
            case .cover(let cover): router.open(cover)
            case .meal: meal = pick.mealStart
            case .penzExpense: penzCapture = true
            case .quick(let kind): quick = kind
            case .area(let hue): router.go(.room(RoomEntry(hue)))
            case .reminder: router.openReminders()
            }
        }
    }

    /// The cover a sheet made wait opens as soon as that sheet is gone.
    private func openCoverAfterSheet() {
        if let cover = coverAfterCapture { coverAfterCapture = nil; router.open(cover) }
        if let start = mealAfterCapture { mealAfterCapture = nil; meal = start }
        if penzAfterCapture { penzAfterCapture = false; penzCapture = true }
        if let q = quickAfterCapture { quickAfterCapture = nil; quick = q }
        if let hue = areaAfterCapture { areaAfterCapture = nil; router.go(.room(RoomEntry(hue))) }
        if reminderPageAfterSheet { reminderPageAfterSheet = false; router.openReminders() }
        if reviewAfterSheet { reviewAfterSheet = false; router.openReview() }
    }

    /// The quick log's own sheets (`mezo-r36n9.154`); each closes itself with the toast to show.
    @ViewBuilder private func quickSheet(_ kind: QuickLog) -> some View {
        let done: (String?) -> Void = { text in quick = nil; if let text { toast = text } }
        switch kind {
        case .water: WaterSheet(onDone: done)
        case .supplements: SupplementsSheet(onDone: done)
        case .sport:
            // S6: the same Log sheet as the Sport room — tonight's Watch workout pre-filled, „Mikor?" kept
            SportLogSheet(tonight: sportStore?.week?.tonight, lastRpe: sportStore?.lastRpe ?? 6, withWhen: true) { payload in
                sportStore?.noteLogged(payload)
                done("\(SportKind(wire: payload.sport).name) · \(payload.durationMinutes) perc rögzítve")
            }
            .task { await sportStore?.load() }
        case .weight: WeightSheet(onDone: done)
        case .sleep: SleepLogSheet(onDone: done)
        case .journal: JournalSheet(onDone: done)
        }
    }

    /// The same sheets in Porcelán: each wears the hue of the main page its data lives on. The sport log is the Sport
    /// room's own sheet (map row 23) and stays as it is until that run.
    @ViewBuilder private func pQuickSheet(_ kind: QuickLog) -> some View {
        let done: (String?) -> Void = { text in quick = nil; if let text { toast = text } }
        switch kind {
        case .water: PWaterSheet(onDone: done).environment(\.pcSkin, .etel).pcSheetStyle([.large])
        case .supplements: PSupplementsSheet(onDone: done).environment(\.pcSkin, .etel).pcSheetStyle([.large])
        case .weight: PWeightSheet(onDone: done).environment(\.pcSkin, .test).pcSheetStyle([.large])
        case .sleep: PSleepSheet(onDone: done).environment(\.pcSkin, .test).pcSheetStyle([.large])
        case .journal: PNaploJournalSheet(onDone: done).environment(\.pcSkin, .naplo).vkScheme()
        case .sport: quickSheet(kind).vkSheetStyle([.large])
        }
    }

    /// The shell's meal composer is done: it goes, its result (nil = he backed out) becomes the meal sheet or the toast
    /// (mezo-r36n9.240), and an open Étel room reads its day again (`mezo-r36n9.239`). `current` is false when that
    /// composer was swiped away before the save answered: then only the toast shows and nothing else is closed.
    static func mealDone(_ saved: MealSaved?, current: Bool = true, meal: inout MealStart?, moment: MealMomentModel,
                         ritmus: RitmusEnvironment?) {
        moment.composerDone(saved, current: current)
        if current { meal = nil }
        guard saved != nil else { return }
        ritmus?.shellMealDone()
    }

    /// The account sheet's detents (`-previewDetent large` opens it tall, for a still; DEBUG).
    static var accountDetents: Set<PresentationDetent> {
        #if DEBUG
        if UserDefaults.standard.string(forKey: "previewDetent") == "large" { return [.large] }
        #endif
        return [.medium, .large]
    }

    /// The look round's alternative (`-pcKeretHue lend`, DEBUG): the page in view lends its hue to the account sheet.
    private var lentSkin: PCSkin? {
        #if DEBUG
        if UserDefaults.standard.string(forKey: "pcKeretHue") == "lend" { return (PCTab(rawValue: ptab) ?? .ma).skin }
        #endif
        return nil
    }

    /// A sheet or cover of the shell's own is up: the workout waits for it (`RitmusRouter.workoutReady`).
    private var covered: Bool {
        capturing || account || meal != nil || penzCapture || quick != nil
            || router.cover != nil || router.reminders != nil || router.review
    }

    var body: some View {
        // The four-tab shell (`mezo-r36n9.288.3`); the orb-ring home (`KezdolapView`) stays in the code, unreferenced.
        // Porcelán experiment (mezo-r36n9.438, this branch only): `ShellFace` picks the Porcelán shell unless `-porcelan NO`.
        ShellFace()
            .environment(router)
            // The „+" panel is a layer, not a sheet (owner 2026-12-07): a pick opens its target at once.
            .overlay {
                if capturing {
                    Group {
                        if porcelain {
                            PCapturePanel(onPick: { pick in capturing = false; handle(pick, afterSheet: false) },
                                          onClose: { capturing = false })
                        } else {
                            CapturePanel(onPick: { pick in capturing = false; handle(pick, afterSheet: false) },
                                         onClose: { capturing = false })
                        }
                    }
                    .transition(reduceMotion ? .opacity
                                : .opacity.combined(with: .scale(scale: 0.85, anchor: .bottomTrailing)))
                }
            }
            .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.32, dampingFraction: 0.86), value: capturing)
        .onChange(of: covered, initial: true) { _, now in router.shellCovered = now }
        .onChange(of: router.workoutAsked, initial: true) { _, asked in
            // Nothing to lose on these two: they go at once. The rest closes when he is done with it.
            if asked { capturing = false; account = false }
        }
        .environment(\.openAccount, { account = true })
        .environment(\.openDestination, { router.go($0) })
        .environment(\.openMeal, { meal = $0 })
        .environment(\.openCapture, { capturing = true })
        .vkToast($toast, action: moment.undo.action(for: toast)) { moment.undo.undo() }
        .mealMoment(moment)
        .onAppear {
            moment.onToast = { toast = $0 }
            moment.onClear = { if toast == $0 { toast = nil } }
            moment.onRefresh = { [weak ritmus] in ritmus?.shellMealDone() }
            #if DEBUG
            if let sample = MealMoment.preview(UserDefaults.standard.string(forKey: "previewMealMoment")) {
                Task { try? await Task.sleep(for: .milliseconds(1500)); moment.arrive(.moment(sample, toast: "")) }
            }
            #endif
        }
        .onChange(of: scenePhase) { _, phase in if phase == .background { moment.undo.commitAllNow() } }
        .vkScheme()
        // page-level presentations (boop-ios.md §9)
        .environment(\.openPick, { handle($0, afterSheet: false) })
        .sheet(item: $meal, onDismiss: { moment.surfaceClosed() }) { start in
            MealComposerSheet(start: start, look: EtelLook.kaja) { saved in
                Self.mealDone(saved, current: meal?.id == start.id, meal: &meal, moment: moment, ritmus: ritmus)
            }
            .onAppear { moment.opened() }
            .presentationDetents([.large])
            .presentationBackground { EtelGround().environment(\.nkRoomLook, EtelLook.kaja) }
            .presentationCornerRadius(34)
            .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $penzCapture) {
            PenzCaptureSheet { done in penzCapture = false; if let done { toast = done } }
                .task { await penz?.load() }
                .penzSheetStyle([.large])
        }
        .sheet(item: $quick) { kind in
            if porcelain { pQuickSheet(kind) } else { quickSheet(kind).vkSheetStyle([.large]) }
        }
        .sheet(isPresented: $previewNaploDay) {
            if let ritmus, let y = ritmus.calendar.date(byAdding: .day, value: -1, to: ritmus.clock()) {
                NaploDayDetail(env: ritmus, date: ritmus.day(of: y))
                    .vkSheetStyle([.large])
            }
        }
        .sheet(isPresented: $previewMegvolt) {
            let y = ritmus.flatMap { env in env.calendar.date(byAdding: .day, value: -1, to: env.clock()).map { env.day(of: $0) } } ?? ""
            WorkoutAsPlannedSheet(templateSessionId: nil, date: y, title: "Edzés", train: train) { done in previewMegvolt = false; if let done { toast = done } }
                .penzSheetStyle([.large])
        }
        .sheet(isPresented: $account, onDismiss: openCoverAfterSheet) {
            if porcelain {
                PAccountSheet(me: me, lent: lentSkin).pcSheetStyle(Self.accountDetents)
            } else {
                AccountSheet(me: me)
                    .vkSheetStyle()
            }
        }
        // The page reads the router's flag here, so the cover presents when anything below asks for it.
        .fullScreenCover(item: Binding(get: { [cover = router.cover] in cover }, set: { router.cover = $0 }),
                         onDismiss: openCoverAfterSheet) { cover in
            switch cover {
            case .checkin:
                if let ritmus {
                    CheckinView(env: ritmus, catchUp: Self.previewCatchUp(ritmus)) { router.close() }
                } else {
                    coverFallback(hue: .mozgas)
                }
            case .este:
                if let ritmus {
                    EsteView(env: ritmus, brief: morning?.brief) { router.close() }
                } else {
                    coverFallback(hue: .pulzus)
                }
            }
        }
        // The Emlékeztetők page (a reminder's notification, Ma's „Mind”) and the new-reminder sheet (the "+" door).
        .fullScreenCover(isPresented: Binding(get: { [r = router.reminders] in r == .page && !HiddenAreas.isHidden(.emlekeztetok) },
                                              set: { if !$0 { router.reminders = nil } }),
                         onDismiss: openCoverAfterSheet) {
            EmlekeztetokPage { router.reminders = nil }
        }
        .sheet(isPresented: Binding(get: { [r = router.reminders] in r == .new && !HiddenAreas.isHidden(.emlekeztetok) },
                                    set: { if !$0 { router.reminders = nil } })) {
            if let store = ReminderHub.store {
                ReminderEditSheet(draft: ReminderDraft(), store: store) { router.reminders = nil }
                    .vkSheetStyle([.large])
            }
        }
        // The Sunday weekly review (`mezo-r36n9.196`): its notification, the Ma wall card, Évad › Most / Hét.
        .fullScreenCover(isPresented: Binding(get: { [r = router.review] in r && !HiddenAreas.isHidden(HiddenArea.evad) }, set: { router.review = $0 }),
                         onDismiss: { reviewWindow = nil; openCoverAfterSheet() }) {
            // The review hosts pushed pages (the menu, a proposal's effects), so the cover has a stack of its own.
            NavigationStack {
                // fallback: asked before the shell was up (a cold launch from the notification), so no onChange captured it
                if let window = reviewWindow ?? evadReviewWindow(now: BoopClock.now()) ?? WeeklyReviewFlow.previewWindow {
                    WeeklyReviewFlow(window: window) { router.review = false }
                        .toolbar(.hidden, for: .navigationBar)
                } else {
                    WeeklyReviewClosed { router.review = false }
                        .toolbar(.hidden, for: .navigationBar)
                }
            }
        }
        // A notification tap while the "+" or account sheet is up: the sheet goes first, then the cover (two
        // presentations never overlap). The same between the full-screen covers: one asked for while another is up
        // waits until that one closes.
        .onChange(of: router.cover) { _, asked in
            guard let asked else { return }
            if capturing || account {
                coverAfterCapture = asked
                router.cover = nil
                capturing = false
                account = false
            } else if router.review {
                coverAfterCapture = asked
                router.cover = nil
            }
        }
        .onChange(of: router.review) { _, asked in
            guard asked else { return }
            // Évad is hidden: the weekly review is asked for by nothing visible, and a stray ask is dropped
            if HiddenAreas.isHidden(HiddenArea.evad) { router.review = false; return }
            if capturing || account {
                router.review = false
                capturing = false
                account = false
                reviewAfterSheet = true
            } else if router.cover != nil || router.reminders == .page {
                router.review = false
                reviewAfterSheet = true
            } else {
                reviewWindow = evadReviewWindow(now: BoopClock.now()) ?? WeeklyReviewFlow.previewWindow
            }
        }
        .onChange(of: router.reminders) { _, asked in
            if asked != nil, HiddenAreas.isHidden(.emlekeztetok) { router.reminders = nil; return }
            guard asked == .page, capturing || account else { return }
            router.reminders = nil
            capturing = false
            account = false
            reminderPageAfterSheet = true
        }
        .onAppear {
            // An old stored place (before the barless home) opens its room once; then the ring is the start again.
            let restored = homeDestination(restored: tabKey)
            if restored != .home { router.go(restored) }
            tabKey = ""
            #if DEBUG
            // Simulator review: `-previewOpen capture|account` opens a sheet,
            // `-previewOpen checkin|checkinDone` the check-in (its first item / its payoff), `-previewOpen este` the close.
            // `-reminders page|edit|edit-linked|denied`, `-previewMaReminders YES`: the Emlékeztetők screens on sample reminders.
            if ReminderPreviewSeed.wanted {
                ReminderPreviewSeed.seed()
                if ReminderPreviewSeed.opensPage { router.openReminders() }
            }
            switch UserDefaults.standard.string(forKey: "previewOpen") {
            case "capture": capturing = true
            case "meal": meal = MealStart()
            case "drink": meal = MealStart(entrance: .drink)
            case "megvolt": previewMegvolt = true
            case "naploDay": previewNaploDay = true
            case "barcode": meal = MealStart(entrance: .barcode)
            case "mealText": meal = MealStart(entrance: .text, text: "csirkemell rizzsel és brokkolival")
            case "account": account = true
            case "penzCapture": penzCapture = true
            // `-previewOpen water|supplements|sport|weight|sleep|journal`: one quick-log sheet.
            case let raw? where QuickLog(rawValue: raw) != nil: quick = QuickLog(rawValue: raw)
            case "checkin", "checkinDone": router.open(.checkin)
            case "reminderNew": router.openNewReminder()
            case "este", "esteDone": router.open(.este)
            // `-previewOpen review -reviewPage 1…5`: the Sunday review on a page (any day of the week).
            case "review": router.openReview()
            default: break
            }
            #endif
        }
        #if DEBUG
        // `-previewScroll 900` opens the pages scrolled.
        .environment(\.nkInitialScrollY, UserDefaults.standard.object(forKey: "previewScroll") == nil
                     ? nil : CGFloat(UserDefaults.standard.double(forKey: "previewScroll")))
        #endif
    }

    /// Simulator review: `-previewCatchup YES` opens the check-in as yesterday's missed dél (DEBUG only).
    private static func previewCatchUp(_ ritmus: RitmusEnvironment) -> CheckinFlow.CatchUp? {
        #if DEBUG
        guard UserDefaults.standard.bool(forKey: "previewCatchup"),
              let y = ritmus.calendar.date(byAdding: .day, value: -1, to: ritmus.clock()) else { return nil }
        return .init(date: ritmus.day(of: y), moment: .delben)
        #else
        return nil
        #endif
    }

    /// No daily loop yet (signing in or out): never an empty cover, always a way back.
    private func coverFallback(hue: Hue) -> some View {
        ZStack(alignment: .topLeading) {
            NKGround(hue: hue)
            Button { router.close() } label: {
                Image(systemName: "chevron.down").font(.system(size: 16, weight: .semibold)).foregroundStyle(VK.fg)
                    .frame(width: 44, height: 44).glassEffect(.clear, in: .circle)
            }
            .buttonStyle(.plain).accessibilityLabel("Bezárom")
            .padding(.leading, 16).padding(.top, 8)
        }
        .vkScheme()
    }

}

/// "hétfő, 06:50" from the device clock, Hungarian.
func hungarianNow(_ date: Date = Date()) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "hu_HU")
    f.dateFormat = "EEEE, HH:mm"
    return f.string(from: date)
}

/// Time-of-day greeting: reggel 5–10, napközben 10–18, este 18–5.
func greeting(_ date: Date = Date(), calendar: Calendar = .current) -> String {
    switch calendar.component(.hour, from: date) {
    case 5..<10: "Jó reggelt"
    case 10..<18: "Szép napot"
    default: "Jó estét"
    }
}

/// "12,4" — one decimal, Hungarian comma.
func hungarianKg(_ kg: Double) -> String { String(format: "%.1f", locale: Locale(identifier: "hu_HU"), kg) }
