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
                if let model { board(model) }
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
                ZMCoinButton(.calendar, label: "Naptár", hint: "Másik nap választása", action: onCalendar)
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
        ZMEtelFocus(model: m, future: m.date > ZMDay.today()) { onOpen(.score) }
            .zmReveal(0)
        if !pending.isEmpty {
            ZMEtelJobCards(cards: pending, online: online, onAction: onCard).zmReveal(1)
        }
        ZMEtelQualityPair(model: m).zmReveal(1)
        ZMEtelSearchWindow { onOpen(.search) }.zmReveal(2)
        ZMEtelPantryRow(rows: shelf) { onOpen(.search) }.zmReveal(3)
        if let menu { ZMEtelWeekTiles(menu: menu, onOpen: onWeek).zmReveal(3) }
        ZMEtelGoalsTile(model: m) { onOpen(.goals) }.zmReveal(3)
        ZMEtelMacroTile(model: m).zmReveal(4)
        ZMEtelNetTile(model: m).zmReveal(5)
        if !m.meals.isEmpty { ZMEtelGlucoseTile(model: m, onMeal: onMeal).zmReveal(6) }
        ZMEtelFactors(factors: KVFactor.all(m.factors), today: m.isToday, onTap: onFactor)
        ZMSectionHead("Idővonal")
        if m.meals.isEmpty {
            ZMEmptyTile(glyph: .etel,
                        title: m.isToday ? "Még nem rögzítettél ma" : (m.date > ZMDay.today() ? "Ez a nap még előtted van"
                                                                                               : "Erre a napra nincs rögzített étkezés"),
                        text: "Az órák melletti + jellel bármikorra beírhatod.",
                        action: m.isToday ? (title: "Rögzítés", run: { openCapture() }) : nil)
        }
        ZMEtelDayGrid(model: m, onMeal: onMeal, onAdd: onAdd)
    }

    /// A day shown from the phone's copy because the fresh read failed.
    private var staleNote: String? {
        guard stale, let problem else { return nil }
        return problem == .offline ? "Nincs net — a legutóbb mentett állapotot látod." : "Nem frissült — a legutóbb mentett állapotot látod."
    }

    // MARK: - first load / nothing to show

    private var skeleton: some View {
        VStack(spacing: ZM.gap) {
            ZMSkeletonTile(height: 236, style: .slate)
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

// MARK: - the focus tile: the day's food score

/// The slate tile: the score dial, the energy eaten against the day's goal, and Atlas's one sentence on what lifted
/// the day and what pulled it down. The whole tile opens the score page.
struct ZMEtelFocus: View {
    let model: KVModel
    var future = false
    let onOpen: () -> Void
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        ZMTapTile(.slate, padding: 18, label: a11y, hint: "Megnyitja, miből áll a pontszám", action: onOpen) {
            VStack(alignment: .leading, spacing: 16) {
                if type.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 8) {
                        ZMLabel(model.isToday ? "A mai étkezésed" : "Aznapi étkezésed")
                        if let w = model.dayWord { ZMChip(w) }
                    }
                } else {
                    HStack(spacing: 8) {
                        ZMLabel(model.isToday ? "A mai étkezésed" : "Aznapi étkezésed")
                        Spacer(minLength: 4)
                        if let w = model.dayWord { ZMChip(w) }
                    }
                }
                if type.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 14) { dial; energy }
                } else {
                    HStack(alignment: .center, spacing: 18) { dial; energy }
                }
                ZMVoice(sentence)
                HStack(spacing: 4) {
                    Spacer(minLength: 0)
                    Text("Miből áll?").font(.footnote.weight(.semibold))
                    ZMGlyphView(.chevron, size: 11, weight: 1.8)
                }
                .zmInk(.secondary)
            }
        }
    }

    private var dial: some View {
        ZMDial(value: model.locked ? nil : model.score.map(Double.init), max: 100,
               text: model.locked || model.score == nil ? "–" : nil,
               word: model.locked ? "zárva" : (model.score == nil ? "nincs adat" : "pont"), size: 136)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private var energy: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZMLabel("Evett energia")
            ZMNumeral(maThousands(model.eaten), unit: model.kcalGoal > 0 ? "/ \(maThousands(model.kcalGoal)) kcal" : "kcal", size: 38)
            if model.kcalGoal > 0 {
                ZMTicks(Double(model.eaten) / Double(model.kcalGoal), count: 22)
                Text(remaining).font(.caption).zmInk(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var remaining: String {
        let left = model.kcalGoal - model.eaten
        return left >= 0 ? "még \(maThousands(left)) kcal fér bele" : "\(maThousands(-left)) kcal a célod fölött"
    }

    /// The same sentence the Kaja page puts under its dial (`KVModel.summary`, the unlock line, the empty day).
    private var sentence: String {
        if future, model.meals.isEmpty { return "Ez a nap még előtted van." }
        if model.locked {
            return model.isToday ? "Rögzíts még \(maThousands(model.kcalToUnlock)) kcal-t a mai pontszámhoz." : "Kevés rögzítés ezen a napon."
        }
        if model.score != nil { return model.summary }
        return model.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzítés."
    }

    private var a11y: String {
        var parts = ["Étel-pontszám"]
        if model.locked { parts.append("zárva") }
        else if let s = model.score { parts.append("\(s)\(model.dayWord.map { ", \($0)" } ?? "")") }
        else { parts.append("nincs pontszám") }
        parts.append("Evett energia \(model.eaten)" + (model.kcalGoal > 0 ? " a \(model.kcalGoal) kilokalóriából" : " kilokalória"))
        parts.append(sentence)
        return parts.joined(separator: ". ")
    }
}
