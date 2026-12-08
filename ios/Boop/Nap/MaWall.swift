import SwiftUI
import BoopCore
import BoopDesign

/// **Ma's living wall** (L0/b, `mezo-r36n9.45`): what Boop wants to say right now — at most three cards in the
/// three fixed roles, the check-in pinned above them while it is due, and "Ma történt" under them.
///
/// The choosing is the engine's (`BoopCore/Morning/Wall.swift`), the drawing is the kit's
/// (`BoopDesign/Napkelte/Wall.swift`); this is the wiring: it asks the registered areas what they have, hands
/// the answer to the engine, and turns a tap into something happening.
struct MaWall: View {
    let brief: Brief
    let ctx: MaiContext
    /// The food area's light read (the plan and the supplement groups) — already on the page.
    let etel: EtelStore
    /// The day's ledger: whether the check-in is due.
    let ledgerDay: DayLedger?
    /// The day page puts the wall under a "Most" heading with the number of cards on it; a surface that already
    /// says what the block is passes false.
    var heading = false
    let onDrill: (Hue) -> Void
    let onCheckIn: () -> Void
    let onMeal: () -> Void
    let onEtelRoom: () -> Void

    /// What he has acted on or dismissed today, and the lines they left behind. Kept per day, so tomorrow starts
    /// clean on its own without anything having to clear it.
    @AppStorage("wallActedDate") private var actedDate = ""
    @AppStorage("wallActed") private var actedRaw = ""
    @AppStorage("wallSettled") private var settledRaw = ""
    @State private var why: WallCandidate?
    /// The Mezociklus list's saved copy (no call of its own): a run paused for 14+ days is a wall card (mezo-r36n9.288.28).
    @State private var mezoGroups: MezoGroups?
    @Environment(\.serverCache) private var serverCache
    /// The season (B6 Évad): its overview and experiments feed the `evad` source; a tap on its card opens the Évad
    /// place (an experiment proposal's „Indulhat" starts it instead).
    @Environment(EvadStore.self) private var evad: EvadStore?
    /// Levél's digest feeds the `level` source; a tap on its card opens the Levél room.
    @Environment(LevelStore.self) private var level: LevelStore?
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    /// Day capacity (B7 K3): the current week's open proposals feed the `kapacitas` source; a tap on its card opens the
    /// Átrendezés page, which the Nap page presents at page level (boop-ios.md §9).
    @Environment(KapacitasStore.self) private var kapacitas: KapacitasStore?
    /// Sport (S6, `mezo-r36n9.206`): tonight's moment feeds the `sport` source; a tap opens the Sport room.
    @Environment(SportStore.self) private var sport: SportStore?
    @Environment(\.openAtrendezes) private var openAtrendezes
    @Environment(\.openDestination) private var openDestination
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var today: String { brief.date }

    // MARK: what the areas have to say

    /// The registry is built here so a new area joins by adding one line — the engine and the kit never learn
    /// its name (B5 Edzés, then Pénz and Levél).
    private var registry: WallRegistry {
        var r = WallRegistry()
        r.register(WallSource(id: WallSources.etel) { [plan = etel.plan, groups = etel.groups, taken = etel.taken] input in
            etelWallCandidates(plan: plan, now: input.now,
                               supplementsDue: dueSupplements(groups, taken: taken, now: input.now))
        })
        r.register(WallSource(id: WallSources.edzes) { [brief] input in
            edzesWallCandidates(brief, now: input.now)
        })
        r.register(WallSource(id: MezoWallID.longPause) { [groups = mezoGroups] input in
            mezoLongPauseWallCandidates(groups, now: input.now)
        })
        r.register(WallSource(id: "brief") { [brief] input in
            briefWallCandidates(brief, now: input.now)
        })
        r.register(WallSource(id: WallSources.evad) { [overview = evad?.overview, experiments = evad?.experiments.data, reviewDone = weeklyReviewLog().doneWeeks,
                                                        doneTick = RitmusRouter.shared.reviewDoneTick] input in
            _ = doneTick   // read in body, so a finished review redraws the wall
            let window = evadReviewWindow(now: input.now)
            let review = evadReviewCandidate(window: window, hasSeason: overview != nil,
                                             done: window.map { reviewDone.contains($0.weekMonday) } ?? false)
            return evadCandidates(overview, experiments: experiments, review: review, now: input.now)
        })
        r.register(WallSource(id: WallSources.sport) { [overview = sport?.week] input in
            sportWallCandidates(overview, now: input.now)
        })
        r.register(WallSource(id: WallSources.level) { [digest = level?.digest] input in
            levelWallCandidates(digest, now: input.now)
        })
        r.register(WallSource(id: WallSources.kapacitas) { [week = kapacitas?.weeks[monday], current = kapacitas?.weeks[thisMonday], queued = kapacitas?.queuedAccepts ?? [], start = todaySessionStart] input in
            kapacitasWallCandidates(week: week, now: input.now, todaySessionStart: start, excluding: queued,
                                    currentWeek: current)
        })
        return r
    }

    /// The Monday of the week on the wall, in the phone's zone: next week's from Sunday 18:00 (K4 Sunday preview).
    private var monday: String { kapacitasWallMonday(ctx.now) }

    /// The Monday of the week holding today: differs from `monday` only on Sunday evening, when an urgent
    /// today-proposal still lives in this week.
    private var thisMonday: String { kapacitasMonday(for: ctx.now) }

    /// Loads the wall's week, and on Sunday evening this week too (its today-proposals may be urgent).
    private func loadKapacitasWeeks() async {
        await kapacitas?.loadWeek(monday: monday)
        if thisMonday != monday { await kapacitas?.loadWeek(monday: thisMonday) }
    }

    /// Today's planned session, still ahead and not done — what makes a today-proposal urgent on the wall.
    private var todaySessionStart: Date? {
        guard let s = brief.day.session, !s.done else { return nil }
        return (s.time ?? s.plannedTime).flatMap { wallClock($0, on: ctx.now) }
    }

    private var wall: Wall {
        buildWall(Self.forceEmpty ? [] : registry.candidates(WallInput(now: ctx.now, day: ctx.now)),
                  now: ctx.now, acted: acted,
                  checkIn: Self.forceEmpty ? .notDue : checkIn,
                  settled: settled, nextVoice: nextVoice)
    }

    /// Simulator review: `-previewWallEmpty YES` shows the quiet wall deliberately. An empty wall is good news
    /// and it is the state hardest to see by accident, so it has its own switch.
    private static var forceEmpty: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "previewWallEmpty")
        #else
        false
        #endif
    }

    private var checkIn: WallCheckIn {
        guard let slot = dueCheckIn(brief, day: ledgerDay, now: ctx.now) else { return .notDue }
        return .due(prompt: "Hogy vagy most?", sub: "Három kérdés, fél perc — a \(slot) óta.")
    }

    var body: some View {
        VStack(spacing: 16) {
            if heading {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("Most").nkFont(28, design: .serif).foregroundStyle(VK.fg)
                    let n = wall.cards.count + (wall.checkIn.isDue ? 1 : 0)
                    if n > 0 {
                        Text("\(n)").nkFont(13, .semibold).foregroundStyle(NK.ground)
                            .frame(minWidth: 22, minHeight: 22)
                            .background(Capsule().fill(VK.fg))
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            }
            if case .due(let prompt, let sub) = wall.checkIn {
                NKWallQuestion(hue: .pulzus, prompt: prompt, sub: sub, onAnswer: onCheckIn,
                               onLater: { settle(id: "checkin", line: "Check-in későbbre téve") })
            }
            if let hero = wall.hero {
                NKWallHero(item: item(hero), onAct: { label in act(hero, label: label) }, onWhy: { why = hero })
            }
            NKWallRows(items: wall.rows.map(item),
                       onAct: { id, label in if let c = wall.rows.first(where: { $0.id == id }) { act(c, label: label) } },
                       onWhy: { id in why = wall.rows.first { $0.id == id } })
            if wall.hero == nil, wall.rows.isEmpty, let line = wall.emptyLine {
                NKWallQuiet(hue: ctx.hue, line: line)
            }
            if !wall.settledToday.isEmpty { settledSection }
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.35), value: wall.cards.map(\.id))
        .sheet(item: $why) { c in whySheet(c) }
        // the season's overview is read once (cached offline) so the wall knows what the Évad page knows
        .task(id: evad.map(ObjectIdentifier.init)) {
            await evad?.load()
            // the experiments too (S4): the proposal and a fresh result are wall cards
            if evad?.overview != nil { await evad?.experiments.load() }
        }
        .task(id: level.map(ObjectIdentifier.init)) { await level?.refresh() }
        .task { mezoGroups = await MezociklusokModel.cachedGroups(serverCache) }
        // the sport overview, cache-first (the ring reads the same store)
        .task(id: sport.map(ObjectIdentifier.init)) { await sport?.load() }
        // the current week's proposals (B7 K3): the week read generates them on the server's first call
        .task(id: kapacitasKey) { await loadKapacitasWeeks() }
        // the wall may ring for what expires: what is on screen now counts as seen, the rest may reach his pocket
        .onAppear { reconcileNotifications(markSeen: true) }
        .onChange(of: allExpiring.map(\.id)) { reconcileNotifications(markSeen: true) }
        // back in the app: the experiments are re-read (a result that finished, a proposal that appeared), the
        // week (the live loop may have proposed a today-change meanwhile), and the wall's notifications are reconciled
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            if evad?.overview != nil { Task { await evad?.experiments.load(force: true) } }
            Task { await loadKapacitasWeeks() }
            reconcileNotifications(markSeen: false)
        }
    }

    /// Every `.expires` candidate the areas have, shown or not.
    private var allExpiring: [WallCandidate] {
        (Self.forceEmpty ? [] : registry.candidates(WallInput(now: ctx.now, day: ctx.now))).filter(\.notifiable)
    }

    private func reconcileNotifications(markSeen: Bool) {
        guard let key = ritmus?.userKey else { return }
        let notifier = WallNotifier.shared(for: key)
        let now = ctx.now, candidates = allExpiring, acted = acted
        if markSeen { notifier.markSeen(wall.cards.filter(\.notifiable).map(\.id), now: now) }
        Task { await notifier.reconcile(candidates, now: now, acted: acted) }
    }

    @State private var settledOpen = false

    /// Re-reads when the store is replaced (sign-in, a preview re-made) or the week turns.
    private var kapacitasKey: String {
        (kapacitas.map { "\(ObjectIdentifier($0).hashValue)" } ?? "-") + "|" + monday
    }

    private var settledSection: some View {
        NKFoldRow("Ma történt", sub: "\(wall.settledToday.count) dolog", hue: ctx.hue, open: $settledOpen) {
            VStack(spacing: 0) {
                ForEach(wall.settledToday) { s in
                    NKSettledRow(line: s.line, at: wallTime(s.at, calendar: .current), hue: ctx.hue)
                }
            }
        }
    }

    private func whySheet(_ c: WallCandidate) -> some View {
        NKSheetFrame(hue: hue(c.area), eyebrow: c.kind.label, title: "Miért ezt mondom?") {
            Text(c.why).nkFont(16).lineSpacing(4).foregroundStyle(VK.fg.opacity(0.88))
                .frame(maxWidth: .infinity, alignment: .leading).padding(20).nkGlass()
            NKBoopCard(pre: "A falon ", em: "három hely", post: " van: ami lejár, ami a legtöbbet javít, és ami történt. Ez a kártya a \(roleName(c.role)) helyén áll.")
        }
        .presentationDetents([.medium])
        .presentationBackground(NK.ground)
        .presentationCornerRadius(34)
        .presentationDragIndicator(.visible)
    }

    // MARK: acting

    /// `label` is the button he pressed (the primary or the secondary).
    private func act(_ c: WallCandidate, label: String) {
        // Átrendezés „Most nem": off the wall for the day, nothing opens (spec anti-goal: a „no" is respected)
        if c.area == WallSources.kapacitas, label == KapacitasWallID.notNow {
            settle(id: c.id, line: "Átrendezés későbbre téve")
            return
        }
        if c.id.hasPrefix("etel-window") { onMeal() }
        else if c.id == "etel-supplements" { onEtelRoom() }
        else if c.id == "edzes-keszulj" || c.id == "edzes-megvolt" { onDrill(.mozgas) }
        else if c.id == MezoWallID.longPause { openDestination(.room(RoomEntry(.mozgas, sub: "mezo"))) }
        else if c.area == WallSources.level { onDrill(.level) }
        else if c.area == WallSources.sport {
            // „Kiegészítem" lands on the Log sheet with the Watch's workout; every other sport card on the room
            openDestination(.room(RoomEntry(.sport, tab: "Ma", sub: c.id == SportWallID.recorded ? "log" : nil)))
        }
        else if let id = evadWallProposalID(c.id) {
            // „Indulhat" starts Boop's experiment proposal right here; the Hatás tab shows it running. Settled only
            // once the server says it started — on a refusal or without a net the card stays (the store re-reads the
            // list, so a proposal the server no longer has drops off by itself; Hatás says why)
            Task {
                if await evad?.experiments.start(id) == true { settle(id: c.id, line: c.settled) }
            }
            return
        }
        else if c.area == WallSources.evad, let target = evadWallTarget(c.id) {
            switch target {
            case .review:
                // „Később" in the review must leave the card: it settles only when the week is marked done
                RitmusRouter.shared.openReview()
                return
            case .etelMenu: openDestination(.room(RoomEntry(.fuel, tab: "Hét", sub: "menu")))
            case .evad(let tab, let sub): openDestination(.room(RoomEntry(.evad, tab: tab, sub: sub)))
            }
        }
        else if c.area == WallSources.kapacitas { openAtrendezes?() }
        settle(id: c.id, line: c.settled)
    }

    private func settle(id: String, line: String) {
        rollDay()
        var ids = acted; ids.insert(id)
        actedRaw = ids.sorted().joined(separator: "\n")
        settledRaw = ([settledLine(id: id, line: line, at: ctx.now)] + settledRaw.split(separator: "\n").map(String.init))
            .joined(separator: "\n")
    }

    // MARK: stored state

    private func rollDay() {
        guard actedDate != today else { return }
        actedDate = today; actedRaw = ""; settledRaw = ""
    }

    private var acted: Set<String> {
        guard actedDate == today else { return [] }
        return Set(actedRaw.split(separator: "\n").map(String.init))
    }

    private var settled: [WallSettled] {
        guard actedDate == today else { return [] }
        return settledRaw.split(separator: "\n").compactMap { parseSettled(String($0)) }
    }

    // MARK: mapping to the kit

    private func item(_ c: WallCandidate) -> NKWallItem {
        NKWallItem(id: c.id, hue: hue(c.area), eyebrow: c.kind.label,
                   when: c.expiresAt.map { "\(wallTime($0, calendar: .current))-ig" } ?? "",
                   text: c.text, sub: c.sub, big: c.big, bigUnit: c.bigUnit,
                   photo: nil,     // the meal's own photo needs the room's heavy day read; see boop-ios.md §9
                   primary: c.primary, secondary: c.secondary)
    }

    private var nextVoice: String? {
        brief.day.checkins.first { !$0.done }?.time
    }
}

// MARK: - Pure helpers (tested in BoopTests/MaWallTests)

/// The area key an area hands in, as a colour world.
func hue(_ area: String) -> Hue {
    switch area {
    case WallSources.etel: .fuel
    case WallSources.edzes: .mozgas
    case WallSources.alvas: .alvas
    case WallSources.energia: .pulzus
    case WallSources.evad: evadHue
    case WallSources.level: .level
    case WallSources.sport: .sport
    case WallSources.kapacitas: kapacitasHue
    default: .forma
    }
}

/// What the wall calls a slot when it explains itself.
func roleName(_ role: WallRole) -> String {
    switch role {
    case .expires: "ami lejár"
    case .improves: "ami a legtöbbet javít"
    case .happened: "ami történt"
    }
}

/// "Reggel · 4" while a daypart's group is still unticked; nil when nothing is owed. The first group whose part
/// of the day has started and that he has not ticked — never a group from later in the day.
func dueSupplements(_ groups: [SupplementGroup], taken: Set<String>, now: Date,
                    calendar: Calendar = .current) -> (label: String, count: Int)? {
    let minutes = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
    guard let g = groups.first(where: { !taken.contains($0.key) && groupStarted($0.key, byMinutes: minutes) })
    else { return nil }
    return (g.label, g.count)
}

/// Has this daypart started? Its indicative clock time is the room's own table, so the wall and the room never
/// disagree about when "Reggel" is.
func groupStarted(_ key: String, byMinutes: Int) -> Bool {
    guard let clock = supplementDayparts.first(where: { $0.key == key })?.clock,
          let parts = Optional(clock.split(separator: ":")), parts.count == 2,
          let h = Int(parts[0]), let m = Int(parts[1]) else { return true }
    return byMinutes >= h * 60 + m
}

/// Which check-in is due now, by its own clock time, and not answered — the slot's label for the question's sub.
func dueCheckIn(_ brief: Brief, day: DayLedger?, now: Date, calendar: Calendar = .current) -> String? {
    let answered = Set((day?.checkIns ?? []).map(\.slot))
    for c in brief.day.checkins where !c.done && !answered.contains(c.slot.rawValue) {
        if let t = wallClock(c.time, on: now, calendar: calendar), t <= now { return "\(c.time)-s" }
    }
    return nil
}

/// "id\tline\tepoch" — one settled card, as stored.
func settledLine(id: String, line: String, at: Date) -> String {
    "\(id)\t\(line)\t\(Int(at.timeIntervalSince1970))"
}

func parseSettled(_ raw: String) -> WallSettled? {
    let parts = raw.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
    guard parts.count == 3, let epoch = TimeInterval(parts[2]) else { return nil }
    return WallSettled(id: parts[0], line: parts[1], at: Date(timeIntervalSince1970: epoch))
}

// MARK: - Opening Átrendezés from the wall

/// The wall's Átrendezés card asks the Nap page to present the page (page level, boop-ios.md §9). Nil = not signed in.
private struct OpenAtrendezesKey: EnvironmentKey { static let defaultValue: (@MainActor @Sendable () -> Void)? = nil }

extension EnvironmentValues {
    var openAtrendezes: (@MainActor @Sendable () -> Void)? {
        get { self[OpenAtrendezesKey.self] }
        set { self[OpenAtrendezesKey.self] = newValue }
    }
}
