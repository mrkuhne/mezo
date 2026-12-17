import SwiftUI
import BoopCore
import BoopDesign

/// **Edzés** in Atlas · Zúzmara (mezo-r36n9.439): the same tab as `EdzesFulView` — the same model, the same actions,
/// every sheet, cover and push still owned by `EdzesRoom` — laid out as the frost board: today's session in the one
/// slate focus tile (Indítás · Folytatom · eredmény · Másik nap · Aznapi mozgás), the running mezociklus as the page's
/// window onto the season (or the Rutin build card when none runs), the two free cards, „A heted" as two tick dials
/// and the sport tile, then „Izmok terhelése". The day is the shared `ZMDay`; Edzés may look at the week ahead, and
/// the room's own selected day (`fulDay`) follows it both ways.
struct ZMEdzesFace: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions
    /// Today's plan could not be read because the phone is offline (the header's „nincs net" pill).
    var offline: Bool = false
    /// Pull to refresh: the room's own loads (today, the week, the sport week).
    /// Today's exercises as the window's route (empty on a rest day, or before the plan is read).
    var stations: [ZMEdzesStation] = []
    var reload: (@MainActor @Sendable () async -> Void)? = nil

    @Environment(ZMDay.self) private var zday: ZMDay?
    @Environment(\.openAccount) private var openAccount

    var body: some View {
        let m = shown
        ZMPage(refresh: reload) {
            header(m)
        } content: {
            VStack(spacing: ZM.gap) {
                ZMEdzesDeck(today: ZMEdzesToday(today: shownToday(m), ageText: m.ageText,
                                                hasMezo: m.mezo != nil, offline: offline || debugOffline, actions: actions,
                                                retry: reload.map { r in { _ = Task { await r() } } }),
                            showToday: showToday(m),
                            sport: ZMSportDayCard(row: sportRow(m) ?? .init(id: "", name: "", when: "", done: false, detail: nil),
                                                  actions: actions),
                            showSport: showSport(m))
                    .zmReveal(0)
                if showRoute(m) {
                    ZMEdzesRouteWindow(stations: stations) { i in open(station: i, m) }.zmReveal(1)
                    if let mezo = m.mezo { ZMEdzesPlanTile(mezo: mezo, actions: actions).zmReveal(1) }
                    else { ZMEdzesSeason(mezo: nil, actions: actions).zmReveal(1) }
                } else {
                    ZMEdzesSeason(mezo: m.mezo, actions: actions).zmReveal(1)
                }
                ZMEdzesFree(actions: actions).zmReveal(2)
                ZMEdzesLoads(loads: m.loads).zmSilentTitle("A heted").zmReveal(3)
                ZMEdzesSport(sport: m.sport, actions: actions).zmReveal(4)
                ZMEdzesMuscles(muscles: m.muscles).zmReveal(5)
                ZMEdzesGymTile(onOpen: actions.openSettings).zmReveal(6)
            }
        }
        // the shared day: a pick on any page moves Edzés too (the week ahead allowed) …
        .onChange(of: zday?.selected, initial: true) { _, _ in
            guard !fixture, let zday else { return }
            let d = zday.day(allowFuture: true)
            if d != model.selectedDate { actions.pickDay(d) }
        }
        // … and a pick made here (the room's calendar sheet) moves every other page.
        .onChange(of: model.selectedDate) { _, d in
            guard !fixture, let zday, d != zday.day(allowFuture: true) else { return }
            zday.pick(d)
        }
    }

    // MARK: - the route

    /// Today's training day with its plan read: the window shows the exercises as the route (the block moves to its
    /// own small tile). Another day, a rest day or no plan: the window keeps the season.
    private func showRoute(_ m: EdzesFulModel) -> Bool {
        guard !stations.isEmpty, m.selectedDate == ZMDay.today() else { return false }
        switch shownToday(m).kind {
        case .workout, .potlas, .done: return true
        default: return false
        }
    }

    /// A station opens what the card's main act opens, at that exercise: the briefing (or the running player), or
    /// the day's result once it is done.
    private func open(station i: Int, _ m: EdzesFulModel) {
        guard stations.indices.contains(i) else { return }
        ZMEdzesFocus.exercise = stations[i].id
        if shownToday(m).primary == .result { actions.result() } else { actions.start() }
    }

    // MARK: - the two cards on top

    private func shownToday(_ m: EdzesFulModel) -> EdzesFulToday { holding ? loadingToday : debugToday ?? m.today }

    /// The selected day's sport (the first one not skipped), when the room read the sport week.
    private func sportRow(_ m: EdzesFulModel) -> EdzesFulSport.Row? {
        guard !holding, debugToday == nil else { return nil }
        return m.sport.rows.first { $0.date == m.selectedDate }
    }

    private func showSport(_ m: EdzesFulModel) -> Bool { sportRow(m) != nil }

    /// The training card: not for „nothing today and no mezociklus" (the build card says it), and not when the day is a
    /// sport day the sport card already shows. While loading or unreadable it stands alone.
    private func showToday(_ m: EdzesFulModel) -> Bool {
        let t = shownToday(m)
        if t.kind == .none && m.mezo == nil { return false }
        if t.kind == .sport && showSport(m) { return false }
        return true
    }

    // MARK: - header

    private func header(_ m: EdzesFulModel) -> some View {
        let byDate = Dictionary(m.week.map { ($0.date, $0) }, uniquingKeysWith: { a, _ in a })
        let week: [ZMWeekDay] = zday?.week(allowFuture: true,
                                          mark: { Self.mark(byDate[$0], running: m.today.progress) },
                                          words: { Self.words(byDate[$0]) })
            ?? m.week.map { d in
                ZMWeekDay(date: d.date, letter: d.letter, number: d.number, isToday: d.isToday, isSelected: d.isSelected,
                          mark: Self.mark(d, running: m.today.progress), accessibility: d.accessibility)
            }
        return ZMHeader(page: "Edzés", dateLine: ZMDay.dateLine(m.selectedDate), isToday: m.selectedDate == ZMDay.today(),
                        offline: offline || debugOffline, week: week,
                        onToday: { pick(nil) }, onPick: { pick($0) },
                        onWeek: { w in
                            if let zday { zday.shift(weeks: w, allowFuture: true) }
                            else { actions.pickDay(EdzesFulBuild.shifted(m.selectedDate, days: 7 * w)) }
                        }) {
            ZMMaDatePill(ymd: m.selectedDate, action: actions.calendar)
            ZMCoinButton(.edzes, label: "Mi van a termemben", hint: "Megnyitja a terem felszereltségét",
                         action: actions.openSettings)
            ZMCoinButton(.settings, label: "Beállítások", hint: "Fiók és beállítások", action: openAccount)
        }
    }

    private func pick(_ d: String?) {
        if let zday { zday.pick(d) } else { actions.pickDay(d ?? ZMDay.today()) }
    }

    /// Edzés's mark on the shared strip: a done session (gym or sport) is a full dot, a planned one a ring — today's
    /// running workout its progress ring — a missed one the dashed ring, a rest day nothing.
    static func mark(_ d: EdzesFulDay?, running: Double?) -> ZMDayMark {
        guard let d else { return .none }
        if d.isToday, let running { return .ring(running) }
        if d.gym == .done || d.sport == .done { return .done }
        if d.gym == .planned || d.sport == .planned { return .dot }
        if d.gym == .missed || d.sport == .missed { return .missed }
        return .none
    }

    static func words(_ d: EdzesFulDay?) -> String {
        guard let d else { return "" }
        func say(_ m: EdzesFulDay.Mark, _ what: String) -> String? {
            switch m {
            case .done: "\(what) megvolt"
            case .planned: "\(what) tervezve"
            case .missed: "\(what) kimaradt"
            case .rest: nil
            }
        }
        let parts = [say(d.gym, "Edzés"), say(d.sport, "Sport")].compactMap { $0 }
        return parts.isEmpty ? "" : parts.joined(separator: ", ") + "."
    }

    // MARK: - review switches

    /// `-holdLoading YES` keeps today's block in its first-load state (simulator review of the skeleton).
    private var holding: Bool { ReviewSwitch.holdLoading }
    private var loadingToday: EdzesFulToday {
        EdzesFulToday(kind: .loading, label: "ma", title: "Betöltöm…", line: nil, primary: .none,
                      canPickOtherDay: false, canTakeToday: false)
    }

    #if DEBUG
    /// `-edzesFul active|none|running|rest|start`: the spike's invented models drawn in this look (simulator review).
    private var fixture: Bool { EdzesFulFixture.asked != nil }
    private var shown: EdzesFulModel {
        guard let v = EdzesFulFixture.asked else { return model }
        let sel = (zday?.day(allowFuture: true)).flatMap { d in (0..<7).first { "2026-12-\(String(format: "%02d", 7 + $0))" == d } } ?? 3
        return EdzesFulFixture.model(v, selected: sel)
    }
    /// `-zmEdzesState problem|offline`: the today tile's error state, with or without the no-net wording (review only;
    /// the copy is the room's own unreachable sentence).
    private var debugState: String? { UserDefaults.standard.string(forKey: "zmEdzesState") }
    private var debugOffline: Bool { debugState == "offline" }
    private var debugToday: EdzesFulToday? {
        guard debugState != nil else { return nil }
        return EdzesFulToday(kind: .unreachable, label: "ma", title: "Most nem érem el",
                             line: "A mai edzéstervedet most nem érem el. Ha visszajön a net, itt lesz.",
                             primary: .none, canPickOtherDay: false, canTakeToday: false)
    }
    #else
    private var fixture: Bool { false }
    private var shown: EdzesFulModel { model }
    private var debugOffline: Bool { false }
    private var debugToday: EdzesFulToday? { nil }
    #endif
}

extension EdzesFulModel {
    /// The day the model is about (the strip's selected day).
    @MainActor var selectedDate: String { week.first(where: \.isSelected)?.date ?? ZMDay.today() }
}
