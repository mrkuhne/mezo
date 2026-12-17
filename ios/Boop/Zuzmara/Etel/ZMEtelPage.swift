import SwiftUI
import BoopCore
import BoopDesign

/// **Étel** in Atlas · Zúzmara (mezo-r36n9.439): the same page as `KajaPage` — the same `KVModel`, the same callbacks
/// into `KajaRoot` (which keeps every store, sheet, destination, the pull-to-refresh and the undo toast) — laid out as
/// the frost board: the day score in the slate focus tile with what lifted and pulled it, the job cards, Minőség ·
/// Vércukorhatás, the search door in the Étel window, the week's menu and list, the goals, the macros, the net energy,
/// the estimated glucose line, every contributor and the hour grid with its „+". The day is the shared `ZMDay`
/// (Étel may look ahead); a day picked here moves every page, a day picked elsewhere moves Étel.
struct ZMEtelPage: View {
    /// nil while the first read of the day is on its way (or failed with nothing cached).
    let model: KVModel?
    /// The store's day ("" before the first read).
    let date: String
    let stale: Bool
    let loading: Bool
    let problem: FoodFetchError?
    let onClose: () -> Void
    let onPick: (String) -> Void
    let onCalendar: () -> Void
    let onOpen: (KajaRoot.Sub) -> Void
    let onMeal: (UUID) -> Void
    let onFactor: (KVFactor) -> Void
    let onAdd: (Int) -> Void
    var pending: [PendingDraft] = []
    var online = true
    var onCard: (PendingCardAction, PendingDraft) -> Void = { _, _ in }
    /// nil = no running Rutin, so there is no weekly menu.
    var menu: EvadMenuStore?
    var onWeek: (KajaRoot.Week) -> Void = { _ in }
    var onRetry: () -> Void = {}

    @Environment(ZMDay.self) private var sharedDay: ZMDay?
    @Environment(\.openAccount) private var openAccount
    @Environment(\.zmTabRoot) private var tabRoot
    @Environment(\.openCapture) private var openCapture
    @Environment(\.foodClient) private var food
    /// The pantry shelf for „Kamra és beolvasott" (a failed or empty read draws no row).
    @State private var shelf: [PantryRow] = []
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var localDay = ZMDay()
    /// The week's scores as last read, so the strip keeps its rings while another day of the same week loads.
    @State private var marks: [String: KajaDay.WeekDay] = [:]

    private var zday: ZMDay { sharedDay ?? localDay }
    private var shown: String { date.isEmpty ? zday.day(allowFuture: true) : date }
    private var isToday: Bool { shown == ZMDay.today() }
    private var waiting: Bool { model == nil && ((loading && problem == nil) || ReviewSwitch.holdLoading) }

    var body: some View {
        ZMPage() {
            header
        } content: {
            VStack(spacing: ZM.gap) {
                if let model { board(Self.review(model)) }
                else if waiting { skeleton.transition(.opacity) }
                else { failed }
            }
            .animation(reduce ? nil : ZMMotion.reveal, value: model == nil)
        }
        // the shared day: a pick on any page moves Étel (it may look ahead)…
        .onChange(of: zday.selected, initial: true) { _, _ in
            let want = zday.day(allowFuture: true)
            if !date.isEmpty, want != date { onPick(want) }
        }
        // …and a day chosen here (the calendar sheet of `KajaRoot`) moves every page
        .onChange(of: date) { old, new in
            guard !new.isEmpty else { return }
            let want = zday.day(allowFuture: true)
            guard new != want else { return }
            if old.isEmpty { onPick(want) } else { zday.pick(new) }
        }
        // re-read whenever the day arrives: an early read may be cancelled while the room is still mounting
        .task(id: model?.date) { if let food, let rows = try? await food.pantry() { shelf = rows } }
        .onChange(of: model?.week, initial: true) { _, week in
            for d in week ?? [] { marks[d.date] = d }
        }
        #if DEBUG
        .overlay { if UserDefaults.standard.bool(forKey: "zmFoodGallery") { ZMEtelFoodGallery() } }
        // simulator review: `-zmEtelSub score|search|goals` opens that page once the day is in
        .task(id: model != nil) {
            guard model != nil, !reviewOpened,
                  let s = UserDefaults.standard.string(forKey: "zmEtelSub").flatMap(KajaRoot.Sub.init(rawValue:)) else { return }
            reviewOpened = true
            try? await Task.sleep(for: .milliseconds(600))
            onOpen(s)
        }
        #endif
    }

    #if DEBUG
    @State private var reviewOpened = false
    #endif

    /// Simulator review: `-zmEtelEmpty YES` shows the day with nothing logged (closed score, no meals); nil in use.
    private static func review(_ m: KVModel) -> KVModel {
        #if DEBUG
        guard UserDefaults.standard.bool(forKey: "zmEtelEmpty") else { return m }
        var e = m
        e.meals = []; e.eaten = 0; e.protein = 0; e.carbs = 0; e.fat = 0; e.score = nil; e.locked = true
        e.kcalToUnlock = 960; e.qualityWord = nil; e.glucoseWord = nil; e.spikes = 0; e.factors = []
        return e
        #else
        return m
        #endif
    }

    // MARK: - header

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !tabRoot {
                ZMCoinButton(.back, label: "Vissza", hint: "Visszalép az előző oldalra", action: onClose)
            }
            ZMHeader(page: "Étel", dateLine: ZMDay.dateLine(shown), isToday: isToday,
                     offline: problem == .offline || !online,
                     week: zday.week(allowFuture: true, mark: weekMark, words: weekWords),
                     onToday: { zday.pick(nil) }, onPick: { zday.pick($0) },
                     onWeek: { zday.shift(weeks: $0, allowFuture: true) }) {
                ZMMaDatePill(ymd: shown, action: onCalendar)
                ZMCoinButton(.settings, label: "Beállítások", hint: "Fiók és beállítások", action: openAccount)
            }
        }
    }

    /// Étel's mark: the day's food score as a ring; a day without a score but with something logged, a dot.
    private func weekMark(_ d: String) -> ZMDayMark {
        if let s = marks[d]?.score { return .ring(Double(s) / 100) }
        if d == model?.date, model?.meals.isEmpty == false { return .dot }
        return .none
    }

    private func weekWords(_ d: String) -> String {
        if let s = marks[d]?.score { return "Étel-pontszám \(s)." }
        if d == model?.date, model?.meals.isEmpty == false { return "Van rögzítés, még nincs pontszám." }
        return marks[d]?.locked == true ? "Zárva." : "Nincs pontszám."
    }

    // MARK: - the board

    @ViewBuilder private func board(_ m: KVModel) -> some View {
        if let note = staleNote {
            ZMErrorTile(note, offline: problem == .offline, retry: onRetry)
        }
        ZMEtelHero(model: m, future: m.date > ZMDay.today()) { onOpen(.score) }
            .zmReveal(0)
        if !pending.isEmpty {
            ZMEtelJobCards(cards: pending, online: online, onAction: onCard).zmReveal(1)
        }
        ZMEtelQualityPair(model: m) { onOpen(.score) }.zmReveal(1)
        ZMEtelSearchWindow { onOpen(.search) }.zmReveal(2)
        if !m.meals.isEmpty { ZMEtelMealRow(meals: m.meals, onMeal: onMeal).zmReveal(2) }
        ZMEtelPantryRow(rows: shelf) { onOpen(.search) }.zmReveal(3)
        if let menu { ZMEtelWeekTiles(menu: menu, onOpen: onWeek).zmReveal(3) }
        ZMEtelGoalsTile(model: m) { onOpen(.goals) }.zmReveal(3)
        ZMEtelMacroTile(model: m).zmReveal(4)
        ZMEtelNetTile(model: m).zmReveal(5)
        if !m.meals.isEmpty { ZMEtelGlucoseTile(model: m, onMeal: onMeal).zmReveal(6) }
        if m.meals.isEmpty {
            // the hour grid below carries its own „+" on every hour: the empty tile only names the state
            ZMEmptyTile(glyph: .etel,
                        title: m.isToday ? "Még nem rögzítettél ma" : (m.date > ZMDay.today() ? "Ez a nap még előtted van"
                                                                                               : "Erre a napra nincs rögzített étkezés"),
                        text: "",
                        action: m.isToday ? (title: "Rögzítés", run: { openCapture() }) : nil)
        }
        ZMEtelDayGrid(model: m, onMeal: onMeal, onAdd: onAdd).zmSilentTitle("Idővonal")
    }

    /// A day shown from the phone's copy because the fresh read failed.
    private var staleNote: String? {
        guard stale, let problem else { return nil }
        return problem == .offline ? "Nincs net — a legutóbb mentett állapotot látod." : "Nem frissült — a legutóbb mentett állapotot látod."
    }

    // MARK: - first load / nothing to show

    private var skeleton: some View {
        VStack(spacing: ZM.gap) {
            ZMSkeletonTile(height: 180, style: .slate)
            ZMPair { ZMSkeletonTile(height: 132) } b: { ZMSkeletonTile(height: 132) }
            ZMSkeletonTile(height: 150)
            ZMSkeletonTile(height: 260)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Töltöm a napot")
    }

    private var failed: some View {
        VStack(spacing: ZM.gap) {
            ZMErrorTile(problem == .offline ? "Nincs net, és ez a nap még nincs elmentve a telefonon." : "Most nem tudom betölteni a napot.",
                        offline: problem == .offline, retry: onRetry)
            ZMEmptyTile(glyph: .etel, title: "Ez a nap most nem látszik",
                        text: "Rögzíteni így is tudsz: a „+” jel elteszi, és elküldöm, amint lehet.",
                        action: (title: "Rögzítés", run: { openCapture() }))
        }
    }
}
