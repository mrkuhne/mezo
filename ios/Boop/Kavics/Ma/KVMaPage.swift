import SwiftUI
import BoopCore
import BoopDesign

/// **Ma** in the Kavics look (`mezo-r36n9.435`, spec `docs/superpowers/research/atlas-kavics/01-design-rendszer.md` §6):
/// „Mit kell ma tudnom?” Glance: Atlas' daily message, the three inlaid dials, the next habit step. Explore: the day as a
/// bento, the week, the habit chains, the Rutin, the experts. Deep: the day's arc.
///
/// The state, the tasks, the day picking and every presentation are the old `MaPage`'s, copied as they were; only the
/// body is new. The brief is the store's (fetched and kept fresh by the shell); a past day is fetched on its own and
/// never replaces the store's today.
struct KVMaPage: View {
    let onScore: (ScoreKind) -> Void
    let onTab: (VKTab) -> Void
    let onRoom: (RoomEntry) -> Void
    let onChat: () -> Void
    /// Opens the Heti tanulás page from the weekly card.
    var onHeti: () -> Void = {}
    /// „A heted”: the Monday card opens the weekly page.
    var onHeted: () -> Void = {}
    @Environment(AHetedStore.self) private var aHeted: AHetedStore?

    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @Environment(\.foodClient) private var food
    @Environment(\.scenePhase) private var scenePhase
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(HealthLink.self) private var link: HealthLink?
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(DayReviewStore.self) private var dayReviews: DayReviewStore?
    @Environment(RutinHub.self) private var rutin: RutinHub?
    @Environment(EvadStore.self) private var evadStore: EvadStore?
    @Environment(SzakertokStore.self) private var szakertok: SzakertokStore?
    @Environment(HabitStore.self) private var szokasok: HabitStore?
    @Environment(KVShell.self) private var kvShell: KVShell?
    @State private var szokasokRoom = false
    @State private var szokasWizard: SzWizardLaunch?
    @State private var rutinLaunch: RutinLaunch?
    @State private var rutinPage = false
    /// Which Rutin card the page zooms out of.
    @State private var rutinZoom = "rutin-card"
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var connecting = false
    @State private var etel = EtelStore()
    /// Today's Kaja score.
    @State private var kaja: KajaDay?
    /// A past day picked from the week strip or the calendar, and its brief once it is here.
    @State private var pastDay: Date?
    @State private var pastBrief: Brief?
    @State private var pastFailed = false
    @State private var calendarOpen = false
    /// „Atlas a tegnapodról” sheet.
    @State private var yesterdayOpen: DayReview?

    private var waiting: Bool { brief == nil && (ReviewSwitch.holdLoading || morning?.loading ?? false || (pastDay != nil && !pastFailed)) }
    private var brief: Brief? { ReviewSwitch.holdLoading ? nil : pastDay == nil ? morning?.brief : pastBrief }

    private var selectedDate: Date { pastDay ?? Date() }
    private var dayYmd: String { KVDates.ymd(selectedDate) }
    private var todayYmd: String { KVDates.ymd(Date()) }

    var body: some View {
        KVPage(head: KVHead(tab: .ma, dateTitle: KVDates.title(selectedDate), dateShort: KVDates.short(selectedDate),
                            isToday: pastDay == nil,
                            week: KVDates.week(selected: dayYmd, today: todayYmd)),
               onPickDay: { pickYmd($0) },
               onWeek: { pickYmd(KVDates.shift(dayYmd, weeks: $0, today: todayYmd)) },
               onCalendar: { calendarOpen = true },
               onToday: { pick(nil) }) {
            content
        }
        .kvFollowDay(mine: pastDay.map { KVDates.ymd($0) }) { day in
            if let day { pickYmd(day) } else { pick(nil) }
        }
        .task(id: vitals != nil) { await vitals?.load() }   // re-runs once the store arrives after sign-in
        .task { await loadFood() }
        .task(id: testadatok != nil) { await testadatok?.loadCard() }
        .task(id: aHeted != nil) { await aHeted?.load() }
        .task(id: szakertok != nil) { await szakertok?.load() }
        .task(id: szokasok != nil) { if SzokasokFeature.enabled { await szokasok?.refresh() } }
        .fullScreenCover(item: $szokasWizard) { l in
            if let szokasok { SzokasVarazslo(store: szokasok, draft: l.draft) { szokasWizard = nil } }
        }
        .onChange(of: RitmusRouter.shared.szokasokChain, initial: true) { _, chain in
            guard chain != nil else { return }
            RitmusRouter.shared.szokasokChain = nil
            if szokasok != nil { szokasokRoom = true }
        }
        .navigationDestination(isPresented: $szokasokRoom) {
            if let szokasok { SzokasokRoom(store: szokasok, onOpenLog: { onRoom($0.room) }).vkPage() }
        }
        .task(id: rutin != nil) { if RutinFeature.enabled { rutin?.reload(); await evadStore?.load() } }
        .fullScreenCover(item: $rutinLaunch) { l in if let rutin { RutinWizardCover(launch: l, hub: rutin) } }
        .navigationDestination(isPresented: $rutinPage) { if let rutin { RutinPage(hub: rutin).vkZoomPage(rutinZoom).vkPage() } }
        .animation(reduceMotion ? nil : .smooth, value: testadatok?.card)
        .animation(reduceMotion ? nil : KVMotion.component, value: waiting)   // the skeleton fades into the brief
        .onChange(of: scenePhase) { _, p in if p == .active { Task { await vitals?.load(); await loadFood(); await testadatok?.loadCard(); await aHeted?.load(); await szakertok?.load(); if SzokasokFeature.enabled { await szokasok?.refresh() }
            if let dayReviews { await dayReviews.load(dayReviews.yesterday, force: true) } } } }
        .connectCover(link, isPresented: $connecting)
        .onChange(of: ritmus?.mealDraftsTick) { Task { await loadFood() } }
        .sheet(item: $yesterdayOpen) { review in
            NapErtekelesSheet(review: review,
                              eyebrow: NaploDate.label(review.date, today: evadToday(BoopClock.now()), calendar: .current),
                              onAsk: { yesterdayOpen = nil; onChat() })
                .vkSheetStyle([.large])
        }
        .task(id: dayReviews?.yesterday) { if let dayReviews { await dayReviews.load(dayReviews.yesterday) } }
        .sheet(isPresented: $calendarOpen) {
            KVCalendarSheet(selected: pastDay ?? Date(), hue: .sage, latest: Date()) { picked in
                calendarOpen = false
                pick(picked)
            }
            .kvSheetStyle()
        }
        #if DEBUG
        // Simulator review: `-maCalendar YES` opens the calendar.
        .task { if UserDefaults.standard.bool(forKey: "maCalendar") { calendarOpen = true } }
        #endif
    }

    private func loadFood() async {
        guard let food else { return }
        async let k = try? food.kajaDay(on: Date(), week: false)
        await etel.loadDay(food: food, now: Date())
        kaja = await k
    }

    // MARK: - Picking a day

    /// A week-strip or shared-day pick: today and later = back to the live day.
    private func pickYmd(_ ymd: String) {
        if ymd >= todayYmd { if pastDay != nil { pick(nil) }; return }
        guard ymd != dayYmd, let d = KVDates.date(ymd) else { return }
        pick(d)
    }

    private func pick(_ day: Date?) {
        // today picked from the calendar = back to the live day (the store's brief)
        let day = day.flatMap { Calendar.current.isDateInToday($0) ? nil : $0 }
        pastDay = day
        pastBrief = nil
        pastFailed = false
        kvShell?.day = day.map { KVDates.ymd($0) }
        guard let day, let morning else { return }
        let ymd = maDayString(day)
        Task {
            do {
                let b = try await morning.brief(for: ymd)
                if pastDay.map(maDayString) == ymd { pastBrief = b }
            } catch {
                if pastDay.map(maDayString) == ymd { pastFailed = true }
            }
        }
    }

    // MARK: - What shows

    private var rutinState: RutinCardState? {
        guard pastDay == nil, RutinFeature.enabled, let rutin else { return nil }
        return RutinCardState.of(season: evadStore?.overview?.season, week: evadStore?.overview?.head.week,
                                 saved: rutin.saved, today: RutinHub.today())
    }

    private var rutinRunning: Bool { if case .active = rutinState { return true } else { return false } }

    private var hasHabits: Bool { SzokasokFeature.enabled && szokasok?.snapshot != nil }

    private var habitsFilled: Bool {
        guard let szokasok else { return false }
        return !szokasok.chains.filter(\.isActive).allSatisfy { $0.habits.isEmpty }
    }

    private var problemNote: String? {
        if pastDay != nil { return pastFailed ? "Ezt a napot most nem érem el." : nil }
        guard let morning, let problem = morning.problem else { return nil }
        let offline = problem == .offline
        if morning.brief != nil { return offline ? "Nem frissült — nincs net." : "Nem frissült." }
        return offline ? "Nincs net — amint visszajön, betöltöm a napot." : "Most nem érem el Atlast."
    }

    private var yesterdayReview: DayReview? {
        guard pastDay == nil, let dayReviews else { return nil }
        return dayReviews.review(for: dayReviews.yesterday)
    }

    private enum Block: Hashable { case notice, hero, dials, skeleton, next, today, week, habits, rutin, experts, arc, empty }

    /// The visible blocks, top to bottom.
    private var blocks: [Block] {
        let isToday = pastDay == nil
        var out: [Block] = []
        if problemNote != nil { out.append(.notice) }
        if brief != nil { out.append(.hero) }
        out.append(.dials)
        if waiting { out.append(.skeleton) }
        if isToday, hasHabits, szokasok != nil { out.append(.next) }
        if brief != nil { out.append(.today) }
        if isToday, testadatok?.card != nil || aHeted?.cardOpen == true { out.append(.week) }
        if isToday, hasHabits, habitsFilled { out.append(.habits) }
        if isToday, rutinState != nil, !rutinRunning || evadStore?.overview != nil { out.append(.rutin) }
        if isToday, szakertok?.rowAvailable ?? false { out.append(.experts) }
        if brief != nil { out.append(.arc) }
        if brief == nil, !waiting, isToday, problemNote == nil { out.append(.empty) }
        return out
    }

    private static let numbered: [Block] = [.dials, .today, .week, .habits, .rutin, .experts, .arc]

    private var content: some View {
        let plan = blocks
        let numbered = plan.filter { Self.numbered.contains($0) }
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(plan.enumerated()), id: \.element) { i, b in
                block(b, number: (numbered.firstIndex(of: b) ?? 0) + 1)
                    .padding(.top, Self.numbered.contains(b) || i == 0 ? 0 : KV.s16)
                    .kvArrive(i)
            }
        }
        .padding(.horizontal, KV.margin)
        .padding(.top, KV.s8)
        .animation(reduceMotion ? nil : KVMotion.component, value: plan)
    }

    @ViewBuilder private func block(_ b: Block, number: Int) -> some View {
        switch b {
        case .notice:
            if let note = problemNote {
                KVNotice(text: note, symbol: "wifi.exclamationmark", actionTitle: "Újra") {
                    if let day = pastDay { pick(day) } else { Task { await morning?.load(date: Date()) } }
                }
            }
        case .hero:
            if let brief { hero(brief) }
        case .dials:
            KVMaSection(index: number, title: "ÁLLAPOTOD") {
                KVMaDials(rings: dailyScores(brief), waiting: waiting, enabled: pastDay == nil, onScore: onScore)
            }
        case .skeleton:
            KVMaSkeleton()
        case .next:
            if let szokasok {
                KVMaNext(store: szokasok, onOpenRoom: { szokasokRoom = true },
                         onOpenWizard: { szokasWizard = SzWizardLaunch.new(szokasok) }, onOpenLog: { onRoom($0.room) })
            }
        case .today:
            if let brief {
                KVMaSection(index: number, title: "A MAI NAPOD") {
                    KVMaToday(brief: brief, kajaPoints: pastDay == nil ? kaja?.score : nil, today: pastDay == nil,
                              vitals: pastDay == nil ? vitals : nil, onKaja: { onRoom(RoomEntry(.fuel)) },
                              onSport: { onTab(.edzes) }, onHealth: { onTab(.test) })
                }
            }
        case .week:
            KVMaSection(index: number, title: "A HETED") { week }
        case .habits:
            if let szokasok {
                KVMaHabits(store: szokasok, index: number, onOpenRoom: { szokasokRoom = true })
            }
        case .rutin:
            KVMaSection(index: number, title: "RUTIN") { rutinBlock }
        case .experts:
            if let szakertok {
                KVMaSection(index: number, title: "SZAKÉRTŐK") { KVMaExperts(store: szakertok) }
            }
        case .arc:
            if let brief {
                KVMaSection(index: number, title: "A NAP ÍVE") { KVMaArc(entries: dayTimeline(brief), brief: brief) }
            }
        case .empty:
            empty(napEmptyState(link))
        }
    }

    // MARK: - Blocks that need the page's own state

    private func hero(_ brief: Brief) -> some View {
        let head = maiCopy(brief, .forma).headline
        let text = brief.brief.map(\.text).joined(separator: " ")
        return KVMaHero(title: head.isEmpty ? "Atlas üzenete" : head,
                        text: text.isEmpty ? "Még gyűjtöm a mai képet." : text,
                        time: maClock(brief.generatedAt), today: pastDay == nil,
                        yesterday: yesterdayReview.map(\.preview),
                        onOpen: onChat, onYesterday: { yesterdayOpen = yesterdayReview })
    }

    /// „A heted” (it wins) or the Monday „Heti tanulás” card, under the old visibility rules.
    @ViewBuilder private var week: some View {
        if let aHeted, aHeted.cardOpen {
            KVMaHeted(store: aHeted, onOpen: onHeted).vkZoomSource(ShellPage.aHeted, radius: KV.rCard)
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
        } else if let card = testadatok?.card {
            KVMaTanulas(card: card, onOpen: onHeti, onDismiss: { Task { await testadatok?.dismissCard() } })
                .vkZoomSource(ShellPage.testadatok(.het), radius: KV.rCard)
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
        }
    }

    @ViewBuilder private var rutinBlock: some View {
        if let state = rutinState {
            if case .active = state, let o = evadStore?.overview {
                KVMaRutinScene(overview: o) { rutinZoom = "rutin-scene"; rutinPage = true }
                    .vkZoomSource("rutin-scene", radius: KV.rCard)
            } else if case .active = state {
                EmptyView()
            } else {
                KVMaRutinCard(state: state, overview: evadStore?.overview) {
                    switch state {
                    case .planned, .active: rutinZoom = "rutin-card"; rutinPage = true
                    default: rutinLaunch = rutin?.startLaunch()
                    }
                }
                .vkZoomSource("rutin-card", radius: KV.rCard)
            }
        }
    }

    /// No brief yet (not connected, first sync, learning, no calendar): the Nap page's state.
    private func empty(_ state: NapEmptyState) -> some View {
        let copy = napCopy(state)
        return VStack(alignment: .leading, spacing: KV.s12) {
            KVHeroArt(name: "kv-ures", hue: .sage, height: 96)
                .frame(maxWidth: .infinity)
            KVEmpty(title: copy.title, text: copy.sentence, hue: .sage,
                    actionTitle: copy.action,
                    action: {
                        switch state {
                        case .notConnected: connecting = true
                        case .offline, .syncFailed: Task { await link?.syncNow() }
                        default: break
                        }
                    })
        }
    }
}
