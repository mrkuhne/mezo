import SwiftUI
import BoopCore
import BoopDesign

/// **Ma in the Atrium** (mezo-r36n9.428): what do I need to know today? The room's window shows the day's light (the
/// sun on its orbit), one glass instrument in front of it carries the three daily scores as arch dials, and the floor
/// opens with Atlas's sentence and one next step, then the day's path, habits, routine, experts and the timeline.
///
/// Everything it shows and does is `MaPage`'s: the same stores, loads, sections (`maSections` decides what exists),
/// sheets, covers and pushed pages. What changed is the composition — and the day is the shell's shared day.
struct AtriumMa: View {
    let onScore: (ScoreKind) -> Void
    let onSelect: (ATRoom) -> Void
    let onRoom: (RoomEntry) -> Void
    let onChat: () -> Void
    var onHeti: () -> Void = {}
    var onHeted: () -> Void = {}

    @Environment(AtriumChrome.self) private var chrome
    @Environment(AHetedStore.self) private var aHeted: AHetedStore?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @Environment(\.foodClient) private var food
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openPick) private var openPick
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(HealthLink.self) private var link: HealthLink?
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(DayReviewStore.self) private var dayReviews: DayReviewStore?
    @Environment(RutinHub.self) private var rutin: RutinHub?
    @Environment(EvadStore.self) private var evadStore: EvadStore?
    @Environment(SzakertokStore.self) private var szakertok: SzakertokStore?
    @Environment(HabitStore.self) private var szokasok: HabitStore?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var szokasokRoom = false
    @State private var szokasWizard: SzWizardLaunch?
    @State private var rutinLaunch: RutinLaunch?
    @State private var rutinPage = false
    @State private var rutinZoom = "rutin-card"
    @State private var connecting = false
    @State private var etel = EtelStore()
    @State private var kaja: KajaDay?
    /// The shared day when it is not today, and its brief once it is here.
    @State private var pastDay: Date?
    @State private var pastBrief: Brief?
    @State private var pastFailed = false
    @State private var yesterdayOpen: DayReview?

    private var waiting: Bool { brief == nil && (ReviewSwitch.holdLoading || morning?.loading ?? false || (pastDay != nil && !pastFailed)) }
    private var brief: Brief? { ReviewSwitch.holdLoading ? nil : pastDay == nil ? morning?.brief : pastBrief }

    var body: some View {
        AtriumPage(room: .ma, onRefresh: { await morning?.load(date: Date()); await loadFood() }) { m in
            hero(m)
        } floor: {
            floor
        }
        .task(id: vitals != nil) { await vitals?.load() }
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
        .animation(reduceMotion ? nil : ATMotion.reveal, value: waiting)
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
        // the shell's shared day: follow it while Ma is the page in front, and catch up when Ma comes back
        .onChange(of: chrome.day) { _, _ in if chrome.room == .ma { syncDay() } }
        .onChange(of: chrome.room) { _, r in if r == .ma { syncDay() } }
        .onAppear(perform: syncDay)
    }

    private func loadFood() async {
        guard let food else { return }
        async let k = try? food.kajaDay(on: Date(), week: false)
        await etel.loadDay(food: food, now: Date())
        kaja = await k
    }

    private func syncDay() {
        let wanted: Date? = chrome.isToday ? nil : chrome.day
        guard wanted.map(maDayString) != pastDay.map(maDayString) else { return }
        pick(wanted)
    }

    private func pick(_ day: Date?) {
        let day = day.flatMap { Calendar.current.isDateInToday($0) ? nil : $0 }
        pastDay = day
        pastBrief = nil
        pastFailed = false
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

    // MARK: Hero — the three scores in one glass instrument in front of the window

    /// Round 2: the reference's instruments, each its own crystal block on the room's photo (`AtriumMaTiles.swift`).
    private func hero(_ m: ATSceneMetrics) -> some View {
        let rings = dailyScores(brief)
        let gap: CGFloat = 12
        let w = m.width - 2 * AT.margin - gap
        let left = (w * 0.58).rounded(), right = w - left
        let today = pastDay == nil
        return VStack(spacing: gap) {
            HStack(alignment: .top, spacing: gap) {
                ATTodayTile(rings: rings, waiting: waiting, enabled: today, onScore: onScore)
                    .frame(width: left)
                ATClockTile()
                    .frame(width: right)
            }
            .frame(height: 152)
            HStack(alignment: .top, spacing: gap) {
                ATMonthTile().frame(width: (w * 0.68).rounded())
                ATQuickTile(onCheckin: { openPick(.cover(.checkin)) }, onWeek: onHeted,
                            onFood: { openPick(.meal(.pick, text: "")) },
                            onHabits: { if szokasok != nil { szokasokRoom = true } })
            }
            .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .top, spacing: gap) {
                ATSleepTile(nights: vitals?.nights ?? [], ring: rings.first { $0.kind == .alvas }, waiting: waiting) {
                    if today { onScore(.alvas) }
                }
                .frame(width: left)
                ATHabitTile(store: szokasok) { szokasokRoom = true }
                    .frame(width: right)
            }
            .fixedSize(horizontal: false, vertical: true)
            if let brief {
                ATBriefPlayer(head: maiCopy(brief, .forma).headline,
                              text: brief.brief.map(\.text).joined(separator: " "),
                              time: today ? "ma \(maClock(brief.generatedAt))" : maClock(brief.generatedAt),
                              alive: today, onChat: onChat, review: yesterdayReview,
                              onReview: { yesterdayOpen = $0 })
            }
        }
        .padding(.horizontal, AT.margin)
        .padding(.top, 6)
    }

    // MARK: Floor

    @ViewBuilder private var floor: some View {
        if waiting {
            VStack(spacing: VK.gap) { MaPlaceholderCards() }
                .padding(.horizontal, 16)
                .transition(.opacity)
        }
        ForEach(sections, id: \.self) { section($0) }
        if brief == nil, !waiting, pastDay == nil, problemNote == nil {
            emptyBlock(napEmptyState(link))
        }
    }

    private var rutinState: RutinCardState? {
        guard pastDay == nil, RutinFeature.enabled, let rutin else { return nil }
        return RutinCardState.of(season: evadStore?.overview?.season, week: evadStore?.overview?.head.week,
                                 saved: rutin.saved, today: RutinHub.today())
    }

    private var sections: [MaSection] {
        maSections(isToday: pastDay == nil, hasBrief: brief != nil, hasTanulasCard: testadatok?.card != nil || aHeted?.cardOpen == true,
                   rutin: rutinState, hasProblem: problemNote != nil,
                   hasSzakertok: szakertok?.rowAvailable ?? false,
                   hasSzokasok: SzokasokFeature.enabled && szokasok?.snapshot != nil)
    }

    @ViewBuilder private func section(_ s: MaSection) -> some View {
        switch s {
        case .rutinCard:
            if let state = rutinState {
                RutinMaCard(state: state, overview: evadStore?.overview) {
                    switch state {
                    case .planned, .active: rutinZoom = "rutin-card"; rutinPage = true
                    default: rutinLaunch = rutin?.startLaunch()
                    }
                }
                .vkZoomSource("rutin-card")
                .padding(.horizontal, 16)
            }
        case .problem:
            if let note = problemNote {
                ATProblem(text: note) {
                    if let day = pastDay { pick(day) } else { Task { await morning?.load(date: Date()) } }
                }
                .padding(.horizontal, AT.margin)
            }
        case .boop:
            EmptyView()   // round 2: Atlas's message is the player tile at the top
        case .szakertok:
            if let szakertok { SzakertokRow(store: szakertok).padding(.horizontal, 16) }
        case .szokasok:
            if let szokasok {
                SzokasokMaCard(store: szokasok, onOpenRoom: { szokasokRoom = true },
                               onOpenWizard: { szokasWizard = SzWizardLaunch.new(szokasok) },
                               onOpenLog: { onRoom($0.room) })
                    .padding(.horizontal, 16)
            }
        case .tanulas:
            Group {
                if let aHeted, aHeted.cardOpen {
                    AHetedMaScene(store: aHeted, onOpen: onHeted).vkZoomSource(ShellPage.aHeted)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
                } else if let card = testadatok?.card {
                    MaTanulasScene(card: card, onOpen: onHeti, onDismiss: { Task { await testadatok?.dismissCard() } })
                        .vkZoomSource(ShellPage.testadatok(.het))
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
                }
            }
            .padding(.horizontal, 16)
        case .rutinScene:
            if let o = evadStore?.overview {
                MaRutinScene(overview: o) { rutinZoom = "rutin-scene"; rutinPage = true }.vkZoomSource("rutin-scene")
                    .padding(.horizontal, 16)
            }
        case .napCarousel:
            if let brief {
                MaNapCarousel(brief: brief, kajaPoints: pastDay == nil ? kaja?.score : nil, today: pastDay == nil,
                              vitals: pastDay == nil ? vitals : nil, onKaja: { onSelect(.etel) },
                              onSport: { onSelect(.edzes) }, onHealth: { onSelect(.test) })
                    .padding(.horizontal, 16)
            }
        case .timeline:
            if let brief { MaTimeline(entries: dayTimeline(brief), brief: brief).padding(.horizontal, 16) }
        }
    }

    /// Atlas's message: the orb, the sentence in Atlas's own serif voice, the brief under it, one next step, and the
    /// yesterday row. Same data and actions as Boop's scene on `MaPage`.
    private func atlasVoice(_ brief: Brief) -> some View {
        let head = maiCopy(brief, .forma).headline
        let text = brief.brief.map(\.text).joined(separator: " ")
        let today = pastDay == nil
        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                ATOrb(size: 30, alive: today)
                Text("ATLAS").atLabel(AT.goldDeep)
                Text(today ? "ma \(maClock(brief.generatedAt))" : maClock(brief.generatedAt))
                    .font(.footnote).foregroundStyle(AT.ink3)
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            ATVoice(text: head.isEmpty ? "Atlas üzenete" : head, detail: nil, style: .title)
                .accessibilityAddTraits(.isHeader)
            Text(text.isEmpty ? "Még gyűjtöm a mai képet." : text)
                .font(.body).foregroundStyle(AT.ink2).lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            ATButton("Beszéljük meg", symbol: "arrow.right", kind: .primary, action: onChat)
            if let review = yesterdayReview {
                ATRows {
                    ATRow(title: "Atlas a tegnapodról", detail: review.preview) { yesterdayOpen = review }
                }
                .accessibilityHint("Megnyitja Atlas rövid értékelését a tegnapi napról")
            }
        }
        .padding(.horizontal, AT.margin)
        .atArrive(0)
    }

    private var yesterdayReview: DayReview? {
        guard pastDay == nil, let dayReviews else { return nil }
        return dayReviews.review(for: dayReviews.yesterday)
    }

    private var problemNote: String? {
        if pastDay != nil { return pastFailed ? "Ezt a napot most nem érem el." : nil }
        guard let morning, let problem = morning.problem else { return nil }
        let offline = problem == .offline
        if morning.brief != nil { return offline ? "Nem frissült — nincs net." : "Nem frissült." }
        return offline ? "Nincs net — amint visszajön, betöltöm a napot." : "Most nem érem el Atlast."
    }

    private func emptyBlock(_ state: NapEmptyState) -> some View {
        let copy = napCopy(state)
        return ATEmpty(glyph: .ma, title: copy.title, text: copy.sentence, button: copy.action) {
            switch state {
            case .notConnected: connecting = true
            case .offline, .syncFailed: Task { await link?.syncNow() }
            default: break
            }
        }
        .padding(.horizontal, AT.margin)
    }
}

/// One daily score as an arch dial with its caption; the same data and spoken label as `MaDialScore`.
struct AtriumScoreDial: View {
    let ring: ScoreRing
    var width: CGFloat = 92
    var waiting = false

    private var hue: ATHue {
        switch ring.kind {
        case .terheles: .terheles
        case .regeneracio: .regeneracio
        case .alvas: .alvas
        }
    }

    var body: some View {
        VStack(spacing: 6) {
            ATArchDial(fraction: ring.percent.map { min(Double($0), 100) / 100 }, value: waiting ? " " : (ring.dialText ?? "–"),
                       unit: nil, label: ring.kind.title, hue: hue, width: width,
                       band: ring.dialBand.map { ($0.lowerBound / 100)...($0.upperBound / 100) })
            if waiting {
                ATBone(width: 54, height: 9).padding(.top, 3)
            } else {
                Text(ring.caption).font(.caption).foregroundStyle(AT.ink2).multilineTextAlignment(.center)
                    .lineLimit(2).minimumScaleFactor(0.85).fixedSize(horizontal: false, vertical: true)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(waiting ? "\(ring.kind.title), töltöm" : ring.accessibility)
    }
}
