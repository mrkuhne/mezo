import SwiftUI
import BoopCore
import BoopDesign

/// **Ma** in Atlas · Zúzmara (mezo-r36n9.439): the same page as `MaPage` — same stores, same order of blocks
/// (`maSections`), same routes, sheets, covers and states — laid out as the frost board: the three daily scores in
/// the slate focus tile, Atlas's message in the window tile, „A mai napod" as a bento of Étel · Edzés · Test, then
/// Szokások, Rutin, Szakértők and the Idővonal. The day comes from the shared `ZMDay`; Ma never looks ahead.
struct ZMMaPage: View {
    let onScore: (ScoreKind) -> Void
    let onTab: (VKTab) -> Void
    let onRoom: (RoomEntry) -> Void
    let onChat: () -> Void
    var onHeti: () -> Void = {}
    var onHeted: () -> Void = {}

    @Environment(ZMDay.self) private var zday
    @Environment(AHetedStore.self) private var aHeted: AHetedStore?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @Environment(SulyStore.self) private var suly: SulyStore?
    @Environment(\.foodClient) private var food
    @Environment(\.openAccount) private var openAccount
    @Environment(\.scenePhase) private var scenePhase
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(HealthLink.self) private var link: HealthLink?
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(DayReviewStore.self) private var dayReviews: DayReviewStore?
    @Environment(RutinHub.self) private var rutin: RutinHub?
    @Environment(EvadStore.self) private var evadStore: EvadStore?
    @Environment(KapacitasStore.self) private var kapacitas: KapacitasStore?
    @Environment(SzakertokStore.self) private var szakertok: SzakertokStore?
    @Environment(HabitStore.self) private var szokasok: HabitStore?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.zmWeather) private var weather
    @Environment(\.colorScheme) private var scheme

    @State private var szokasokRoom = false
    @State private var szokasWizard: SzWizardLaunch?
    @State private var rutinLaunch: RutinLaunch?
    @State private var rutinPage = false
    @State private var rutinZoom = "rutin-card"
    @State private var connecting = false
    @State private var kaja: KajaDay?
    @State private var pastDay: Date?
    @State private var pastBrief: Brief?
    @State private var pastFailed = false
    @State private var calendarOpen = false
    @State private var forecastOpen = false
    @State private var messageOpen = false
    @State private var yesterdayOpen: DayReview?

    private var waiting: Bool { brief == nil && (ReviewSwitch.holdLoading || morning?.loading ?? false || (pastDay != nil && !pastFailed)) }
    private var brief: Brief? { ReviewSwitch.holdLoading ? nil : pastDay == nil ? morning?.brief : pastBrief }
    private var isToday: Bool { pastDay == nil }
    private var shownDay: String { pastDay.map(maDayString) ?? ZMDay.today() }

    var body: some View {
        ZMPage(refresh: { await refreshAll() }) {
            header
        } content: {
            VStack(spacing: ZM.gap) {
                if let note = problemNote {
                    ZMErrorTile(note, offline: morning?.problem == .offline) {
                        if let day = pastDay { pick(day) } else { Task { await morning?.load(date: Date()) } }
                    }
                }
                if let brief { hero(brief).zmReveal(0) } else { focus.zmReveal(0) }
                if waiting { waitingTiles.transition(.opacity) }
                ForEach(Array(sections.enumerated()), id: \.element) { i, s in section(s).zmReveal(i + 1) }
                if brief == nil, !waiting, pastDay == nil, problemNote == nil { emptyTile(napEmptyState(link)) }
            }
        }
        .task(id: vitals != nil) { await vitals?.load() }
        .task { await loadFood() }
        .task(id: testadatok != nil) { await testadatok?.loadCard() }
        .task(id: aHeted != nil) { await aHeted?.load() }
        .task(id: szakertok != nil) { await szakertok?.load() }
        .task(id: szokasok != nil) { if SzokasokFeature.enabled { await szokasok?.refresh() } }
        .task(id: suly != nil) { try? await Task.sleep(for: .seconds(2)); if !Task.isCancelled { await suly?.load() } }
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
        .navigationDestination(isPresented: $forecastOpen) {
            if let kapacitas {
                AtrendezesPage(monday: kapacitasMonday(for: BoopClock.now()), crumb: "Ma", close: { forecastOpen = false })
                    .environment(kapacitas).vkPage()
            }
        }
        .task(id: kapacitas != nil) {
            let monday = kapacitasMonday(for: BoopClock.now())
            if let kapacitas, kapacitas.weeks[monday] == nil { await kapacitas.loadWeek(monday: monday) }
        }
        .animation(reduceMotion ? nil : ZMMotion.reveal, value: waiting)
        .animation(reduceMotion ? nil : ZMMotion.component, value: testadatok?.card)
        .onChange(of: scenePhase) { _, p in if p == .active { Task { await refreshAll() } } }
        .connectCover(link, isPresented: $connecting)
        .onChange(of: ritmus?.mealDraftsTick) { Task { await loadFood() } }
        .sheet(isPresented: $messageOpen) {
            if let brief {
                ZMAtlasMessageSheet(headline: maiCopy(brief, .forma).headline, texts: brief.brief.map(\.text),
                                    onChat: { messageOpen = false; onChat() })
                    .vkSheetStyle([.large])
            }
        }
        .task { if UserDefaults.standard.bool(forKey: "zmAtlasMessage") { try? await Task.sleep(for: .seconds(6)); messageOpen = true } }
        .sheet(item: $yesterdayOpen) { review in
            NapErtekelesSheet(review: review,
                              eyebrow: NaploDate.label(review.date, today: evadToday(BoopClock.now()), calendar: .current),
                              onAsk: { yesterdayOpen = nil; onChat() })
                .vkSheetStyle([.large])
        }
        // an unstructured read: the shell may mount the page twice while it settles, and a cancelled first read would
        // leave the store's re-ask pause to skip the second (same guard as the Napló page)
        .task(id: dayReviews?.yesterday) { if let dayReviews { Task { await dayReviews.load(dayReviews.yesterday) } } }
        .sheet(isPresented: $calendarOpen) {
            VKCalendarSheet(selected: pastDay ?? Date(), hue: .terheles, latest: Date()) { picked in
                calendarOpen = false
                zday.pick(date: picked)
            }
            .vkSheetStyle()
        }
        // the shared day: any page's pick moves Ma too (never past today)
        .onChange(of: zday.selected, initial: true) { _, _ in
            let d = zday.day(allowFuture: false)
            let target = d == ZMDay.today() ? nil : ZMDay.date(d)
            if target.map(maDayString) != pastDay.map(maDayString) { pick(target) }
        }
    }

    private func refreshAll() async {
        await vitals?.load(); await loadFood(); await testadatok?.loadCard(); await aHeted?.load(); await szakertok?.load()
        if SzokasokFeature.enabled { await szokasok?.refresh() }
        if let dayReviews { await dayReviews.load(dayReviews.yesterday, force: true) }
        if pastDay == nil { await morning?.load(date: Date()) }
    }

    private func loadFood() async {
        guard let food else { return }
        kaja = try? await food.kajaDay(on: Date(), week: false)
    }

    // MARK: - header

    private var header: some View {
        ZMHeader(page: "Ma", dateLine: ZMDay.dateLine(shownDay), isToday: isToday,
                 offline: morning?.problem == .offline,
                 week: zday.week(allowFuture: false, mark: weekMark, words: weekWords),
                 onToday: { zday.pick(nil) }, onPick: { zday.pick($0) },
                 onWeek: { zday.shift(weeks: $0, allowFuture: false) }) {
            ZMMaDatePill(ymd: shownDay) { calendarOpen = true }
            ZMCoinButton(.settings, label: "Beállítások", hint: "Fiók és beállítások", action: openAccount)
        }
    }

    /// Ma's mark on the week: a day Atlas has looked back on carries a dot; today carries the Terhelés ring.
    private func weekMark(_ d: String) -> ZMDayMark {
        if d == ZMDay.today(), let f = dailyScores(morning?.brief).first?.fraction { return .ring(f) }
        return dayReviews?.review(for: d) != nil ? .dot : .none
    }

    private func weekWords(_ d: String) -> String {
        dayReviews?.review(for: d) != nil ? "Van napértékelés." : ""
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

    // MARK: - the focus tile: three daily scores

    private var focus: some View {
        ZMTile(.slate, padding: 18) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 6) {
                    ForEach(dailyScores(brief)) { ring in
                        Button { onScore(ring.kind) } label: { ZMMaScore(ring: ring, waiting: waiting) }
                            .buttonStyle(ZMPressStyle())
                            // a small clip radius: the default card radius cut the caption's ends on narrow phones
                            .vkZoomSource(ShellPage.score(ring.kind), radius: 10)
                            .accessibilityHint(isToday ? "Megnyitja a \(ring.kind.title) részleteit" : "")
                            .disabled(!isToday)
                    }
                }
            }
        }
        // the title and the „frissítve" time live for VoiceOver only; the three dials say what they are
        .zmSilentTitle((isToday ? "A mai állapotod" : "Aznapi állapotod")
                       + (isToday ? brief.map { ", frissítve \(maClock($0.generatedAt))" } ?? "" : ""))
    }

    private var waitingTiles: some View {
        VStack(spacing: ZM.gap) {
            ZMSkeletonTile(height: 180)
            ZMPair { ZMSkeletonTile(height: 150) } b: { ZMSkeletonTile(height: 150) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Töltöm a napot")
    }

    // MARK: - sections (same order and rules as MaPage)

    private var rutinState: RutinCardState? {
        guard pastDay == nil, RutinFeature.enabled, let rutin else { return nil }
        return RutinCardState.of(season: evadStore?.overview?.season, week: evadStore?.overview?.head.week,
                                 saved: rutin.saved, today: RutinHub.today())
    }

    private var sections: [MaSection] {
        maSections(isToday: pastDay == nil, hasBrief: brief != nil, hasTanulasCard: testadatok?.card != nil || aHeted?.cardOpen == true,
                   rutin: rutinState, hasProblem: false,
                   hasSzakertok: szakertok?.rowAvailable ?? false,
                   hasSzokasok: SzokasokFeature.enabled && szokasok?.snapshot != nil)
    }

    @ViewBuilder private func section(_ s: MaSection) -> some View {
        switch s {
        case .rutinCard:
            if let state = rutinState {
                ZMMaRutinTile(card: RutinMaCard(state: state, overview: evadStore?.overview, tap: {})) {
                    switch state {
                    case .planned, .active: rutinZoom = "rutin-card"; rutinPage = true
                    default: rutinLaunch = rutin?.startLaunch()
                    }
                }
                .vkZoomSource("rutin-card")
            }
        case .problem: EmptyView()   // drawn above the focus tile
        case .boop:
            if let review = yesterdayReview { yesterdayTile(review) }
        case .szakertok:
            if let szakertok { ZMMaSzakertok(store: szakertok) }
        case .szokasok:
            if let szokasok {
                ZMMaSzokasok(store: szokasok, onOpenRoom: { szokasokRoom = true },
                             onOpenWizard: { szokasWizard = SzWizardLaunch.new(szokasok) },
                             onOpenLog: { onRoom($0.room) })
            }
        case .tanulas:
            if let aHeted, aHeted.cardOpen {
                ZMMaHeted(store: aHeted, onOpen: onHeted).vkZoomSource(ShellPage.aHeted)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.97)))
            } else if let card = testadatok?.card {
                ZMMaTanulas(card: card, onOpen: onHeti, onDismiss: { Task { await testadatok?.dismissCard() } })
                    .vkZoomSource(ShellPage.testadatok(.het))
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.97)))
            }
        case .rutinScene:
            if let o = evadStore?.overview {
                ZMMaRutinScene(overview: o) { rutinZoom = "rutin-scene"; rutinPage = true }.vkZoomSource("rutin-scene")
            }
        case .napCarousel:
            if let brief {
                VStack(spacing: ZM.gap) {
                    ZMMaDayBento(brief: brief, kajaPoints: isToday ? kaja?.score : nil, today: isToday,
                                 vitals: isToday ? vitals : nil,
                                 onKaja: { onRoom(RoomEntry(.fuel)) }, onSport: { onTab(.edzes) }, onHealth: { onTab(.test) },
                                 day: shownDay, onNaplo: { onTab(.naplo) })
                    // the day's ridge: Atlas's predicted energy with the check-ins on its crest (no curve, no tile)
                    ZMMaRidgeTile(brief: brief, day: shownDay, today: isToday)
                    // the week as weather (the reference grid): only with a known calendar, only for this week
                    if isToday, let week = kapacitas?.weeks[kapacitasMonday(for: BoopClock.now())],
                       week.days.contains(where: \.calendarKnown) {
                        ZMMaForecastTile(week: week, today: ZMDay.today()) { forecastOpen = true }
                    }
                }
            }
        case .timeline:
            if let brief { ZMMaTimeline(entries: dayTimeline(brief)) }
        }
    }

    /// One hero: the landscape with Atlas's headline (tap = the whole message), one line from real data (the night's
    /// sleep) and the three score dials along the bottom, white over the picture.
    private func hero(_ brief: Brief) -> some View {
        let head = maiCopy(brief, .forma).headline
        let text = brief.brief.map(\.text).joined(separator: " ")
        let rings = dailyScores(brief)
        let night = rings.first { $0.kind == .alvas && $0.percent != nil }.flatMap { $0.caption.isEmpty ? nil : $0.caption }
        let nightLine = night.map { "\(isToday ? "Az éjjel" : "Aznap éjjel") \($0) alvás jött össze." }
        // slate words on the light morning sky, white ones on the night
        let words: Color = (weather ?? .calm).skyIsDark(night: scheme == .dark) ? .white : Color(red: 0.07, green: 0.16, blue: 0.24)
        return ZMMaHeroFrame(rings: rings) {
            VStack(alignment: .leading, spacing: 0) {
                Button { messageOpen = true } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            ZMGlyphView(.atlas, size: 16).foregroundStyle(words)
                            Text(isToday ? "Atlas" : "Atlas · aznap")
                                .font(.caption.weight(.semibold)).foregroundStyle(words.opacity(0.85))
                        }
                        Text(head.isEmpty ? "Atlas üzenete" : head)
                            .font(.system(.title, design: .serif).weight(.medium)).foregroundStyle(words)
                            .lineLimit(3).minimumScaleFactor(0.7)
                            .fixedSize(horizontal: false, vertical: true)
                        if let nightLine {
                            Text(nightLine).font(.system(.subheadline, design: .serif).italic())
                                .foregroundStyle(words.opacity(0.9)).lineLimit(2).minimumScaleFactor(0.8)
                        }
                    }
                    .padding(.trailing, ZMLook.classic ? 0 : 148)   // the figure stands at the right: the words keep clear of it
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(ZMPressStyle())
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(head.isEmpty ? "Atlas üzenete" : head). \(nightLine.map { $0 + " " } ?? "")\(text)"
                                    + (isToday ? ", frissítve \(maClock(brief.generatedAt))" : ""))
                .accessibilityHint("Megnyitja Atlas teljes üzenetét")
                Spacer(minLength: 8)
                HStack(alignment: .top, spacing: 4) {
                    ForEach(rings) { ring in
                        Button { onScore(ring.kind) } label: { ZMMaScore(ring: ring, waiting: waiting, compact: true) }
                            .buttonStyle(ZMPressStyle())
                            .vkZoomSource(ShellPage.score(ring.kind), radius: 10)
                            .accessibilityHint(isToday ? "Megnyitja a \(ring.kind.title) részleteit" : "")
                            .disabled(!isToday)
                    }
                }
                // the picture is dark in both appearances: the dials take the light-mode slate inks (white)
                .environment(\.zmOnSlate, true)
                .environment(\.colorScheme, .light)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private func yesterdayTile(_ review: DayReview) -> some View {
        ZMTapTile(.milk, padding: 14, label: "Atlas a tegnapodról. \(review.preview)",
                  hint: "Megnyitja Atlas rövid értékelését a tegnapi napról", action: { yesterdayOpen = review }) {
            HStack(spacing: 12) {
                ZMGlyphView(.book, size: 18).foregroundStyle(ZM.glacier)
                Text("Tegnap").font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink)
                Spacer(minLength: 0)
            }
        }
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

    private func emptyTile(_ state: NapEmptyState) -> some View {
        let copy = napCopy(state)
        return ZMEmptyTile(glyph: .ma, title: copy.title, text: copy.sentence,
                           action: copy.action.map { a in (a, {
                               switch state {
                               case .notConnected: connecting = true
                               case .offline, .syncFailed: Task { await link?.syncNow() }
                               default: break
                               }
                           }) })
    }
}

/// One daily score in the focus tile: the tick dial, its name and caption.
struct ZMMaScore: View {
    let ring: ScoreRing
    var waiting = false
    /// In the hero the night's length is Atlas's italic line; the dial keeps only its name.
    var compact = false

    /// What still earns a line under the dial: the night's length, and „Becslés" (an estimate is not a measurement).
    /// The Terhelés goal is the band on the dial, the Regeneráció sentence and „Nincs mai adat" the dial's own „–";
    /// VoiceOver keeps all of them (`ring.accessibility`).
    private var caption: String? {
        guard ring.percent != nil, !compact else { return nil }
        switch ring.kind {
        case .alvas: return ring.caption.isEmpty ? nil : ring.caption
        case .regeneracio: return ring.caption == "Becslés" ? ring.caption : nil
        case .terheles: return nil
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            ZMDial(value: ring.percent.map { Double(min($0, 100)) }, max: 100, band: ring.dialBand,
                   text: ring.dialText, word: ring.over ? "felett" : nil, size: compact ? 86 : 92)
            Text(ring.kind.title).font(.subheadline.weight(.semibold)).foregroundStyle(ZM.onSlate)
                .lineLimit(1).minimumScaleFactor(0.7)
            if waiting { ZMBone(56, height: 9).zmShimmer() } else if let caption {
                // one line if it fits, then one smaller line
                ViewThatFits(in: .horizontal) {
                    Text(caption).font(.caption).lineLimit(1)
                    Text(caption).font(.caption2).lineLimit(1)
                }
                .foregroundStyle(ZM.onSlate2)
            }
        }
        .padding(.bottom, 2)
        .frame(maxWidth: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(waiting ? "\(ring.kind.title), töltöm" : ring.accessibility)
        .accessibilityAddTraits(.isButton)
    }
}
