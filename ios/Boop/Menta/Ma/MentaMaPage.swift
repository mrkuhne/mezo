import SwiftUI
import BoopCore
import BoopDesign

/// **Ma in the Menta look** — „mit kell ma tudnom, mire figyeljek?”. The same data, order and actions as `MaPage`
/// (audit 01): the hero says the day in one sentence and offers the one next thing, three score tiles open their
/// pages, then the blocks in the order of `maSections` (the module list a server-ordered dashboard will later
/// send): problem, Atlas's message, the weekly card, „A mai napod”, habits, Rutin, experts, timeline.
/// The day is the frame's shared `MentaDay`; a past day shows only what `MaPage` showed for one.
struct MentaMaPage: View {
    let onScore: (ScoreKind) -> Void
    let onTab: (VKTab) -> Void
    let onRoom: (RoomEntry) -> Void
    let onChat: () -> Void
    var onHeti: () -> Void = {}
    var onHeted: () -> Void = {}

    var body: some View {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "mentaKit") { MentaKitGallery() } else { page }
        #else
        page
        #endif
    }

    private var page: some View {
        MentaMaContent(onScore: onScore, onTab: onTab, onRoom: onRoom, onChat: onChat, onHeti: onHeti, onHeted: onHeted)
    }
}

private struct MentaMaContent: View {
    let onScore: (ScoreKind) -> Void
    let onTab: (VKTab) -> Void
    let onRoom: (RoomEntry) -> Void
    let onChat: () -> Void
    let onHeti: () -> Void
    let onHeted: () -> Void

    @Environment(MentaDay.self) private var day
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @Environment(AHetedStore.self) private var aHeted: AHetedStore?
    @Environment(\.foodClient) private var food
    @Environment(\.scenePhase) private var scenePhase
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(RitmusRouter.self) private var router: RitmusRouter?
    @Environment(HealthLink.self) private var link: HealthLink?
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(DayReviewStore.self) private var dayReviews: DayReviewStore?
    @Environment(RutinHub.self) private var rutin: RutinHub?
    @Environment(EvadStore.self) private var evadStore: EvadStore?
    @Environment(SzakertokStore.self) private var szakertok: SzakertokStore?
    @Environment(HabitStore.self) private var szokasok: HabitStore?
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var kaja: KajaDay?
    @State private var pastBrief: Brief?
    @State private var pastFailed = false
    @State private var connecting = false
    @State private var yesterdayOpen: DayReview?
    @State private var szokasokRoom = false
    @State private var szokasWizard: SzWizardLaunch?
    @State private var rutinLaunch: RutinLaunch?
    @State private var rutinPage = false
    @State private var expertsPage = false
    @State private var expertsToday = false

    private var past: Date? { day.picked.flatMap { $0 > day.today ? nil : $0 } }
    private var isToday: Bool { past == nil }
    private var waiting: Bool {
        brief == nil && (ReviewSwitch.holdLoading || morning?.loading ?? false || (past != nil && !pastFailed))
    }
    private var brief: Brief? { ReviewSwitch.holdLoading ? nil : past == nil ? morning?.brief : pastBrief }

    var body: some View {
        MTPage(tab: .ma) {
            VStack(alignment: .leading, spacing: MT.s5) {
                MentaMaHero(brief: brief, isToday: isToday, past: past, waiting: waiting,
                            next: nextStep, onChat: onChat)
                    .mtMargin().mtAppear(0)
                scoreTiles.mtMargin().mtAppear(1)
                if waiting {
                    VStack(spacing: MT.s4) { MTSkeletonSlab(lines: 3, tall: true); MTSkeletonSlab(lines: 2) }
                        .mtMargin()
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("A nap betöltése folyamatban")
                        .transition(.opacity)
                }
                ForEach(Array(sections.enumerated()), id: \.element) { i, s in
                    section(s).mtAppear(i + 2)
                }
                if brief == nil, !waiting, isToday, problemNote == nil {
                    emptyBlock(napEmptyState(link)).mtMargin()
                }
            }
            .animation(MTMotion.pick(MTMotion.component, reduce: reduce), value: waiting)
            .animation(MTMotion.pick(MTMotion.component, reduce: reduce), value: testadatok?.card)
        }
        .task(id: vitals != nil) { await vitals?.load() }
        .task { await loadFood() }
        .task(id: testadatok != nil) { await testadatok?.loadCard() }
        .task(id: aHeted != nil) { await aHeted?.load() }
        .task(id: szakertok != nil) { await szakertok?.load() }
        .task(id: szokasok != nil) { if SzokasokFeature.enabled { await szokasok?.refresh() } }
        .task(id: rutin != nil) { if RutinFeature.enabled { rutin?.reload(); await evadStore?.load() } }
        .task(id: dayReviews?.yesterday) { if let dayReviews { await dayReviews.load(dayReviews.yesterday) } }
        .onChange(of: day.pickedKey, initial: true) { _, _ in pick(past) }
        .onChange(of: scenePhase) { _, p in
            guard p == .active else { return }
            Task {
                await vitals?.load(); await loadFood(); await testadatok?.loadCard(); await aHeted?.load()
                await szakertok?.load()
                if SzokasokFeature.enabled { await szokasok?.refresh() }
                if let dayReviews { await dayReviews.load(dayReviews.yesterday, force: true) }
            }
        }
        .onChange(of: ritmus?.mealDraftsTick) { Task { await loadFood() } }
        .onChange(of: RitmusRouter.shared.szokasokChain, initial: true) { _, chain in
            guard chain != nil else { return }
            RitmusRouter.shared.szokasokChain = nil
            if szokasok != nil { szokasokRoom = true }
        }
        // presentations: all on the page root (boop-ios.md §9)
        .connectCover(link, isPresented: $connecting)
        .fullScreenCover(item: $szokasWizard) { l in
            if let szokasok { SzokasVarazslo(store: szokasok, draft: l.draft) { szokasWizard = nil } }
        }
        .fullScreenCover(item: $rutinLaunch) { l in if let rutin { RutinWizardCover(launch: l, hub: rutin) } }
        .navigationDestination(isPresented: $szokasokRoom) {
            if let szokasok { SzokasokRoom(store: szokasok, onOpenLog: { onRoom($0.room) }).vkPage() }
        }
        .navigationDestination(isPresented: $rutinPage) {
            if let rutin { RutinPage(hub: rutin).vkZoomPage("mt-rutin").vkPage() }
        }
        .navigationDestination(isPresented: $expertsPage) {
            if let szakertok {
                SzakertokPage(store: szakertok, onClose: { expertsPage = false }).vkZoomPage("mt-szakertok").vkPage()
            }
        }
        .sheet(isPresented: $expertsToday) {
            if let szakertok {
                SzakertokTodaySheet(store: szakertok, onAll: { expertsToday = false; expertsPage = true },
                                    onCheckin: router.map { r in { expertsToday = false; r.open(.checkin) } })
                    .vkSheetStyle([.large])
            }
        }
        .sheet(item: $yesterdayOpen) { review in
            NapErtekelesSheet(review: review,
                              eyebrow: NaploDate.label(review.date, today: evadToday(BoopClock.now()), calendar: .current),
                              onAsk: { yesterdayOpen = nil; onChat() })
                .vkSheetStyle([.large])
        }
    }

    // MARK: - Loading

    private func loadFood() async {
        guard let food else { return }
        kaja = try? await food.kajaDay(on: Date(), week: false)
    }

    /// The shared day changed: today = the store's brief; another day = fetched apart, never replacing today's.
    private func pick(_ d: Date?) {
        pastBrief = nil
        pastFailed = false
        guard let d, let morning else { return }
        let ymd = maDayString(d)
        Task {
            do {
                let b = try await morning.brief(for: ymd)
                if past.map(maDayString) == ymd { pastBrief = b }
            } catch {
                if past.map(maDayString) == ymd { pastFailed = true }
            }
        }
    }

    // MARK: - The one next thing (the hero's pill)

    private var nextStep: MentaMaHero.Next? {
        guard isToday, let brief else { return nil }
        let hour = Calendar.current.component(.hour, from: BoopClock.now())
        let checkins = brief.day.checkins
        if let router, hour < 12, checkins.contains(where: { $0.slot == .morning && !$0.done }) {
            return .init(title: "Reggeli check-in", symbol: "arrow.right") { router.open(.checkin) }
        }
        if let router, hour >= 18, checkins.contains(where: { $0.slot == .evening && !$0.done }) {
            return .init(title: "Lezárom a napot", symbol: "arrow.right") { router.open(.este) }
        }
        if let s = brief.day.session, !s.done {
            return .init(title: "A mai edzésed", symbol: "arrow.right") { onTab(.edzes) }
        }
        return .init(title: "Beszéljük meg Atlasszal", symbol: "arrow.right", soft: true, action: onChat)
    }

    // MARK: - The three scores

    private var scoreTiles: some View {
        let rings = dailyScores(brief)
        let tiles = ForEach(rings) { r in scoreTile(r) }
        return Group {
            if typeSize.isAccessibilitySize {
                VStack(spacing: MT.s3) { tiles }
            } else {
                HStack(alignment: .top, spacing: MT.s3) { tiles }
            }
        }
    }

    private func scoreTile(_ r: ScoreRing) -> some View {
        let object = switch r.kind { case .terheles: "sneakers"; case .regeneracio: "heart"; case .alvas: "pillow" }
        let ink: MTInk = switch r.kind { case .terheles: .peach; case .regeneracio: .leaf; case .alvas: .sky }
        let action: (() -> Void)? = isToday && brief != nil ? { onScore(r.kind) } : nil
        return MTMetricTile(label: r.kind.title, value: waiting ? nil : r.percent.map(String.init), unit: r.percent == nil ? nil : "%",
                            object: object, ink: ink, action: action) {
            VStack(alignment: .leading, spacing: 6) {
                if waiting {
                    MTBone(width: 60, height: 10)
                } else {
                    MentaMaBand(fraction: r.fraction, band: r.band, over: r.over, ink: ink)
                    Text(r.caption).font(MT.caption).foregroundStyle(MT.ink3).lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .vkZoomSource(MentaRoute.score(r.kind), radius: 24)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(waiting ? "\(r.kind.title), töltöm" : r.accessibility)
        .accessibilityHint(action == nil ? "" : "Megnyitja a pontszám oldalát")
        .accessibilityAddTraits(action == nil ? [] : .isButton)
    }

    // MARK: - Blocks

    private var rutinState: RutinCardState? {
        guard isToday, RutinFeature.enabled, let rutin else { return nil }
        return RutinCardState.of(season: evadStore?.overview?.season, week: evadStore?.overview?.head.week,
                                 saved: rutin.saved, today: RutinHub.today())
    }

    private var sections: [MaSection] {
        maSections(isToday: isToday, hasBrief: brief != nil,
                   hasTanulasCard: testadatok?.card != nil || aHeted?.cardOpen == true,
                   rutin: rutinState, hasProblem: problemNote != nil,
                   hasSzakertok: szakertok?.rowAvailable ?? false,
                   hasSzokasok: SzokasokFeature.enabled && szokasok?.snapshot != nil)
    }

    @ViewBuilder private func section(_ s: MaSection) -> some View {
        switch s {
        case .problem:
            if let note = problemNote {
                MTProblem(kind: morning?.problem == .offline ? .offline : .error, text: note, actionTitle: "Újra") {
                    if let past { pick(past) } else { Task { await morning?.load(date: Date()) } }
                }
                .mtMargin()
            }
        case .boop:
            if let brief { message(brief).mtMargin() }
        case .tanulas:
            if let aHeted, aHeted.cardOpen {
                MentaMaHeted(store: aHeted, onOpen: onHeted).vkZoomSource(ShellPage.aHeted, radius: MT.rHero).mtMargin()
                    .transition(reduce ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            } else if let card = testadatok?.card {
                MentaMaTanulas(card: card, onOpen: onHeti, onDismiss: { Task { await testadatok?.dismissCard() } })
                    .vkZoomSource(ShellPage.testadatok(.het), radius: MT.rHero).mtMargin()
                    .transition(reduce ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            }
        case .napCarousel:
            if let brief {
                MentaMaDayRail(brief: brief, today: isToday, kajaPoints: isToday ? kaja?.score : nil,
                               vitals: isToday ? vitals : nil,
                               onFood: { onRoom(RoomEntry(.fuel)) }, onSport: { onTab(.edzes) }, onHealth: { onTab(.test) })
            }
        case .szokasok:
            if let szokasok {
                MentaMaHabits(store: szokasok, onOpenRoom: { szokasokRoom = true },
                              onOpenWizard: { szokasWizard = SzWizardLaunch.new(szokasok) },
                              onOpenLog: { onRoom($0.room) })
                    .mtMargin()
            }
        case .rutinCard, .rutinScene:
            if let state = rutinState {
                MentaMaRutin(state: state, overview: evadStore?.overview) {
                    switch state {
                    case .planned, .active: rutinPage = true
                    default: rutinLaunch = rutin?.startLaunch()
                    }
                }
                .vkZoomSource("mt-rutin", radius: MT.rCard)
                .mtMargin()
            }
        case .szakertok:
            if let szakertok {
                MentaMaExperts(store: szakertok, onOpenPage: { expertsPage = true }, onOpenToday: { expertsToday = true },
                               onCheckin: router.map { r in { r.open(.checkin) } })
                    .vkZoomSource("mt-szakertok", radius: MT.rCard)
                    .mtMargin()
            }
        case .timeline:
            if let brief { MentaMaTimeline(entries: dayTimeline(brief), brief: brief) }
        }
    }

    /// Atlas's message of the day (the brief's lines), and the „a tegnapodról” row under it.
    private func message(_ brief: Brief) -> some View {
        let text = brief.brief.map(\.text).joined(separator: " ")
        let time = maClock(brief.generatedAt)
        return VStack(spacing: MT.s3) {
            MTAtlasNote(eyebrow: isToday ? "Atlas · ma \(time)" : "Atlas · \(time)",
                        text: text.isEmpty ? "Még gyűjtöm a mai képet." : text,
                        moreTitle: "Beszéljük meg", onMore: onChat)
            if let review = yesterdayReview {
                MTRow(object: "notepad", title: "Atlas a tegnapodról", line: review.preview) { yesterdayOpen = review }
                    .padding(.horizontal, MT.s4).padding(.vertical, MT.s2)
                    .mtMilk(radius: 24)
                    .accessibilityHint("Megnyitja a rövid értékelést a tegnapi napról")
            }
        }
    }

    private var yesterdayReview: DayReview? {
        guard isToday, let dayReviews else { return nil }
        return dayReviews.review(for: dayReviews.yesterday)
    }

    private var problemNote: String? {
        if past != nil { return pastFailed ? "Ezt a napot most nem érem el." : nil }
        guard let morning, let problem = morning.problem else { return nil }
        let offline = problem == .offline
        if morning.brief != nil { return offline ? "Nem frissült — nincs net." : "Nem frissült." }
        return offline ? "Nincs net — amint visszajön, betöltöm a napot." : "Most nem érem el Atlast."
    }

    /// No brief yet (not connected, first sync, learning, no calendar): the day's own empty state.
    private func emptyBlock(_ state: NapEmptyState) -> some View {
        let copy = napCopy(state)
        return MTEmpty(object: "sprout", title: copy.title, text: copy.sentence, actionTitle: copy.action) {
            switch state {
            case .notConnected: connecting = true
            case .offline, .syncFailed: Task { await link?.syncNow() }
            default: break
            }
        }
    }
}

// MARK: - The hero

struct MentaMaHero: View {
    struct Next {
        let title: String
        let symbol: String
        var soft = false
        let action: () -> Void
    }

    let brief: Brief?
    let isToday: Bool
    let past: Date?
    let waiting: Bool
    let next: Next?
    let onChat: () -> Void

    var body: some View {
        MTHero(eyebrow: past.map { MentaDay.format("MMMM d., EEEE", $0) }, lead: lead, title: title,
               object: object, objectSize: 150) {
            if let next {
                MTPill(title: next.title, kind: next.soft ? .soft : .primary, symbol: next.symbol, action: next.action)
            } else if waiting {
                MTBone(width: 180, height: 16)
            }
        }
    }

    private var lead: String {
        guard isToday else { return "Így telt:" }
        let hour = Calendar.current.component(.hour, from: BoopClock.now())
        return hour < 10 ? "Jó reggelt," : hour < 18 ? "Szép napot," : "Jó estét,"
    }

    private var title: String {
        if waiting { return "a napod készül…" }
        guard let brief else { return isToday ? "még üres a mai kép." : "erről a napról nincs összefoglaló." }
        let head = maiCopy(brief, .forma).headline
        return head.isEmpty ? "itt a mai képed." : head
    }

    /// The day's object: the session, the sport, the evening, or a quiet day.
    private var object: String {
        guard let d = brief?.day else { return "sprout" }
        if d.session != nil { return "dumbbell" }
        if !d.sport.isEmpty { return "sneakers" }
        if isToday, Calendar.current.component(.hour, from: BoopClock.now()) >= 19 { return "candle" }
        return "sprout"
    }
}

/// A score's bar under the tile's number: the arc's share, the Terhelés target band lit behind it, a peach tip when
/// over 100.
struct MentaMaBand: View {
    let fraction: Double?
    let band: ClosedRange<Int>?
    let over: Bool
    let ink: MTInk

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(MT.track)
                if let band {
                    let lo = CGFloat(band.lowerBound) / 100, hi = CGFloat(min(band.upperBound, 100)) / 100
                    Capsule().fill(ink.soft).frame(width: max(4, g.size.width * (hi - lo))).offset(x: g.size.width * lo)
                }
                if let fraction {
                    Capsule().fill(over ? MT.peach : ink.fill).frame(width: max(6, g.size.width * fraction))
                }
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}
