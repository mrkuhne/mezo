import SwiftUI
import BoopCore
import BoopDesign

// The bell (mezo-r36n9.460, spec 2026-12-14-boop-csengo-ertesitesek): reads the stores the app already loads,
// asks the rules (`csengoOpen`) what waits on him, keeps the small memory (`CsengoState`) and the two phone
// notifications (`CsengoNotifier`) in step. Nothing here is stored but ids and moments.

/// One card of the sheet (or one „Korábban" row).
struct CsengoCard: Identifiable, Equatable {
    let id: String
    let kind: CsengoKind
    let area: String
    let icon: String
    let hue: Color
    let title: String
    let body: String
    /// „ma 18:30", „18:00 óta", „holnap reggel", „hétfő".
    let when: String
    let action: String
    /// The shell's screen name (`openScreen`): menu, a_heted, naplo, suly, lista.
    let screen: String
    var new = false
}

enum CsengoCopy {
    static func card(_ t: CsengoTodo, new: Bool, now: Date, calendar: Calendar) -> CsengoCard {
        var c = base(t.kind, id: t.id)
        c.new = new
        return c.with(when: when(t, now: now, calendar: calendar))
    }

    static func past(_ p: CsengoPast, now: Date, calendar: Calendar) -> CsengoCard {
        base(p.kind, id: p.id).with(when: dayWord(p.at, now: now, calendar: calendar))
    }

    private static func base(_ kind: CsengoKind, id: String) -> CsengoCard {
        switch kind {
        case .menu:
            CsengoCard(id: id, kind: kind, area: "Étel · Heti menü", icon: "fork.knife", hue: VKHue.kaja.strong,
                       title: "Kész a jövő heti menü", body: "Nézd át, cserélj, ha valami nem tetszik, és hagyd jóvá.",
                       when: "", action: "Megnézem a menüt", screen: "menu")
        case .heted:
            CsengoCard(id: id, kind: kind, area: "Napló · A heted", icon: "calendar", hue: VK.terheles,
                       title: "Lezárhatod a hetet", body: "Kész a múlt heti összefoglaló: nézd meg, mi ment jól.",
                       when: "", action: "Megnézem a hetet", screen: "a_heted")
        case .este:
            CsengoCard(id: id, kind: kind, area: "Napló · Este", icon: "moon.stars", hue: VK.alvas,
                       title: "Nyitva az esti bejelentkezés", body: "Két perc: hogy telt a nap, mennyire vagy fáradt.",
                       when: "", action: "Bejelentkezem", screen: "naplo")
        case .meres:
            CsengoCard(id: id, kind: kind, area: "Test · Súly", icon: "scalemass", hue: VK.regen,
                       title: "Holnap reggel mérj", body: "A heti tanuláshoz még kell egy mérés ezen a héten.",
                       when: "", action: "Megnyitom a súlyt", screen: "suly")
        case .lista:
            CsengoCard(id: id, kind: kind, area: "Étel · Bevásárlólista", icon: "cart", hue: VKHue.kaja.strong,
                       title: "Kész a bevásárlólista", body: "A jóváhagyott menüből.",
                       when: "", action: "Megnyitom a listát", screen: "lista")
        }
    }

    private static func when(_ t: CsengoTodo, now: Date, calendar: Calendar) -> String {
        switch t.kind {
        case .este: "18:00 óta"
        case .meres: "holnap reggel"
        case .heted: "ma"
        case .menu, .lista: t.since.map { dayWord($0, now: now, calendar: calendar) + " " + clock($0, calendar) } ?? "ma"
        }
    }

    private static let days = ["hétfő", "kedd", "szerda", "csütörtök", "péntek", "szombat", "vasárnap"]

    /// „ma", „tegnap", or the weekday.
    static func dayWord(_ d: Date, now: Date, calendar: Calendar) -> String {
        let n = calendar.dateComponents([.day], from: calendar.startOfDay(for: d), to: calendar.startOfDay(for: now)).day ?? 0
        if n == 0 { return "ma" }
        if n == 1 { return "tegnap" }
        return days[(calendar.component(.weekday, from: d) + 5) % 7]
    }

    private static func clock(_ d: Date, _ calendar: Calendar) -> String {
        let c = calendar.dateComponents([.hour, .minute], from: d)
        return String(format: "%d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
}

private extension CsengoCard {
    func with(when: String) -> CsengoCard {
        var c = CsengoCard(id: id, kind: kind, area: area, icon: icon, hue: hue, title: title, body: body, when: when,
                           action: action, screen: screen)
        c.new = new
        return c
    }
}

@MainActor @Observable
final class CsengoModel {
    let state: CsengoState
    private let notifier: CsengoNotifier?
    private let clock: () -> Date
    private let calendar: Calendar
    private(set) var open: [CsengoTodo] = []
    private(set) var listReady: CsengoTodo?
    /// Phone syncs run one at a time, in order: an older one can never finish after a newer one.
    private var syncing: Task<Void, Never>?
    /// The last weigh-in tick the bell has read the weigh-ins for.
    private var weighInsSeen = 0

    init(state: CsengoState, notifier: CsengoNotifier? = CsengoNotifier(), clock: @escaping () -> Date = { BoopClock.now() },
         calendar: Calendar = .current) {
        self.state = state; self.notifier = notifier; self.clock = clock; self.calendar = calendar
    }

    /// The cards that wait, in the rules' order.
    var cards: [CsengoCard] {
        let now = clock()
        return state.waiting(open).map { CsengoCopy.card($0, new: state.isNew($0.id), now: now, calendar: calendar) }
    }

    /// „Korábban": handled in the last 14 days, plus the shopping list once the menu is approved.
    var earlier: [CsengoCard] {
        let now = clock()
        return state.earlier(extra: listReady.map { [$0] } ?? []).map { CsengoCopy.past($0, now: now, calendar: calendar) }
    }

    /// The number on the bell.
    var count: Int { state.count(open) }

    func later(_ id: String) { state.later(id) }
    func handle(_ id: String) { state.handle(id) }
    func markAllSeen() { state.markAllSeen(open) }

    /// Reads the stores (nil = not there: that to-do stays quiet) and brings the bell and the phone up to date.
    func refresh(evad: EvadStore?, aHeted: AHetedStore?, ritmus: RitmusEnvironment?, suly: SulyStore?,
                 testadatok: TestadatokStore?) async {
        // A weigh-in logged anywhere („+", chat) since the last look: the store reads once, so ask it again.
        if let ritmus, let suly, ritmus.weightTick != weighInsSeen {
            weighInsSeen = ritmus.weightTick
            await suly.load(force: true)
        }
        var known: Set<CsengoKind> = [.lista]
        if evad?.overview != nil { known.insert(.menu) }
        if aHeted?.current != nil { known.insert(.heted) }
        if ritmus != nil { known.insert(.este) }
        if suly?.snapshot != nil { known.insert(.meres) }
        var inputs = CsengoInputs(menu: evad?.overview?.menu, hetedOpen: aHeted?.cardOpen ?? false, hetedMonday: aHeted?.reviewed,
                                  eveningDone: ritmus.map { Self.eveningDone($0, now: clock()) },
                                  weighInDates: suly?.snapshot?.logs.map(\.date) ?? [],
                                  minWeighInDays: testadatok?.card?.minWeighInDays ?? 2)
        // weigh-ins not known yet: no „mérj" card and no ring on a guess
        if suly?.snapshot == nil { inputs.minWeighInDays = 0 }
        #if DEBUG
        if let sample = Self.previewInputs() { inputs = sample; known = Set(CsengoKind.allCases) }
        #endif
        await update(inputs, known: known)
    }

    /// The rules' answer for `inputs`, the memory reconciled, the phone's two notifications synced.
    func update(_ inputs: CsengoInputs, known: Set<CsengoKind> = Set(CsengoKind.allCases)) async {
        let now = clock()
        open = csengoOpen(inputs, now: now, calendar: calendar)
        listReady = csengoListReady(inputs.menu, now: now, calendar: calendar)
        state.reconcile(open, known: known)
        let wall = inputs.menu.flatMap { m -> Date? in
            guard let start = evadWeekStartDate(m.weekStart, calendar: calendar) else { return nil }
            return WallRingTime.fire(expiresAt: start, now: csengoMenuMoment(m, calendar: calendar) ?? now, calendar: calendar)
        }
        guard let notifier else { return }
        let rings = csengoRings(menu: inputs.menu, weighInDates: inputs.weighInDates,
                                minWeighInDays: inputs.minWeighInDays, wallMenuRing: wall, now: now, calendar: calendar)
        let unknown = Set(CsengoKind.allCases).subtracting(known)
        let previous = syncing
        let state = state
        let task = Task { @MainActor in
            await previous?.value
            await notifier.sync(rings, unknown: unknown, book: state)
        }
        syncing = task
        await task.value
    }

    /// Sign-out: this account's rings are cancelled.
    func signOut() async { await notifier?.clearAll() }

    /// Today's evening moment („20:00") is done — checked in, or the day closed.
    static func eveningDone(_ env: RitmusEnvironment, now: Date) -> Bool {
        let today = env.today
        let ledger = env.ledger.ledger(for: today)
        let moments = DayFour.build(date: today, today: today, checkIns: ledger.checkIns, closed: ledger.close != nil,
                                    now: now, calendar: env.calendar)
        if case .done = moments.first(where: { $0.slot == "20:00" })?.state { return true }
        return false
    }

    #if DEBUG
    /// `-previewCsengo all`: invented inputs („például") through the real rules — every card open at 19:00 on a
    /// Wednesday-or-later evening; launch with `-previewEvening YES` so the evening ones show.
    static func previewInputs() -> CsengoInputs? {
        guard UserDefaults.standard.string(forKey: "previewCsengo") == "all" else { return nil }
        let cal = Calendar.current
        let now = BoopClock.now()
        let monday = cal.date(byAdding: .day, value: 7 - (cal.component(.weekday, from: now) + 5) % 7, to: cal.startOfDay(for: now))!
        let weekday = (cal.component(.weekday, from: now) + 5) % 7
        return CsengoInputs(menu: EvadMenuStatus(weekStart: csengoDay(monday, calendar: cal), weekId: "w-pelda", status: "proposed",
                                                 menuDay: weekday, menuTime: "18:00"),
                            hetedOpen: true, hetedMonday: csengoDay(cal.date(byAdding: .day, value: -14, to: monday)!, calendar: cal),
                            eveningDone: false, weighInDates: [], minWeighInDays: 2)
    }
    #endif
}

// MARK: - Opening the sheet from a tab's head

/// Opens the bell's sheet from any tab's head; the sheet hangs on the shell.
private struct OpenBellKey: EnvironmentKey { static let defaultValue: @MainActor @Sendable () -> Void = {} }
extension EnvironmentValues {
    var openBell: @MainActor @Sendable () -> Void {
        get { self[OpenBellKey.self] }
        set { self[OpenBellKey.self] = newValue }
    }
}

/// The bell for a tab's head: the count from the model, the opener from the environment.
struct CsengoBell: View {
    @Environment(\.openBell) private var openBell
    @Environment(CsengoModel.self) private var model: CsengoModel?
    var body: some View { VKBellButton(count: model?.count ?? 0) { openBell() } }
}
