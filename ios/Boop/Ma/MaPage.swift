import SwiftUI
import BoopCore
import BoopDesign

/// **Ma** — the new home (spec §5.2, §11, `mezo-r36n9.288.3`): how am I today, why, what next. The three daily rings
/// in the lit top panel, Boop's message, Kaja, Sport, Egészségfigyelő and the day's Idővonal; every card opens its
/// place. The brief is the store's (fetched and kept fresh by the shell); a past day picked from the date menu is
/// fetched on its own and never replaces the store's today.
struct MaPage: View {
    let onScore: (ScoreKind) -> Void
    let onTab: (VKTab) -> Void
    let onRoom: (RoomEntry) -> Void
    let onChat: () -> Void
    /// Opens the Heti tanulás page from the Monday card (`mezo-r36n9.288.29`).
    var onHeti: () -> Void = {}
    /// „A heted” (mezo-r36n9.320): the Monday scene opens the weekly page.
    var onHeted: () -> Void = {}
    @Environment(AHetedStore.self) private var aHeted: AHetedStore?

    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @Environment(\.foodClient) private var food
    @Environment(\.openAccount) private var openAccount
    @Environment(\.scenePhase) private var scenePhase
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(HealthLink.self) private var link: HealthLink?
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(DayReviewStore.self) private var dayReviews: DayReviewStore?
    @Environment(RutinHub.self) private var rutin: RutinHub?
    @Environment(EvadStore.self) private var evadStore: EvadStore?
    /// Boop szakértői (mezo-r36n9.362): the Szakértők row under Boop's message.
    @Environment(SzakertokStore.self) private var szakertok: SzakertokStore?
    @Environment(HabitStore.self) private var szokasok: HabitStore?
    @State private var szokasokRoom = false
    @State private var szokasWizard: SzWizardLaunch?
    /// The Rutin wizard and page (mezo-r36n9.317), behind `RutinFeature.enabled`.
    @State private var rutinLaunch: RutinLaunch?
    @State private var rutinPage = false
    /// Which Rutin card the page zooms out of (mezo-r36n9.358).
    @State private var rutinZoom = "rutin-card"
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var connecting = false
    @State private var etel = EtelStore()
    /// Today's Kaja score (mezo-r36n9.288.8).
    @State private var kaja: KajaDay?
    /// A past day picked from the date menu, and its brief once it is here.
    @State private var pastDay: Date?
    @State private var pastBrief: Brief?
    @State private var pastFailed = false
    @State private var calendarOpen = false
    /// „Boop a tegnapodról” sheet (`mezo-r36n9.327`).
    @State private var yesterdayOpen: DayReview?

    /// The Pára shell's Ma: the shared header and week, the blocks in the mist (the logic below is the same).
    var para = false
    @Environment(ParaDay.self) private var sharedDay: ParaDay?
    @Environment(SulyStore.self) private var sulyStore: SulyStore?
    @State private var paraScroll: String?
    /// Atlas's message page (the Ma page itself shows only a small row).
    @State private var paraMessageOpen = false

    private var waiting: Bool { brief == nil && (ReviewSwitch.holdLoading || morning?.loading ?? false || (pastDay != nil && !pastFailed)) }
    private var brief: Brief? { ReviewSwitch.holdLoading ? nil : pastDay == nil ? morning?.brief : pastBrief }

    var body: some View {
        Group { if para { paraFace } else { classicFace } }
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
        }   // decides whether the Szakértők row exists at all
        .task(id: rutin != nil) { if RutinFeature.enabled { rutin?.reload(); await evadStore?.load() } }
        .fullScreenCover(item: $rutinLaunch) { l in if let rutin { RutinWizardCover(launch: l, hub: rutin) } }
        .navigationDestination(isPresented: $rutinPage) { if let rutin { RutinPage(hub: rutin).vkZoomPage(rutinZoom).vkPage() } }
        .animation(reduceMotion ? nil : .smooth, value: testadatok?.card)
        .animation(reduceMotion ? nil : VKMotion.reveal, value: waiting)   // the skeleton fades into the brief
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
            VKCalendarSheet(selected: pastDay ?? Date(), hue: .terheles, latest: Date()) { picked in
                calendarOpen = false
                pick(picked)
            }
            .vkSheetStyle()
        }
        #if DEBUG
        // Simulator review: `-maCalendar YES` opens the calendar.
        .task { if UserDefaults.standard.bool(forKey: "maCalendar") { calendarOpen = true } }
        #endif
    }

    private var classicFace: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: VK.gap) {
                hero.id("top")
                VStack(spacing: VK.gap) {
                    if waiting { MaPlaceholderCards().transition(.opacity) }
                    ForEach(sections, id: \.self) { section($0) }
                    if brief == nil {
                        if !waiting, pastDay == nil, problemNote == nil {
                            emptyCard(napEmptyState(link))
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 170)   // room for the Boop bar and the tab bar
        }
        .scrollIndicators(.hidden)
        #if DEBUG
        // Simulator review: `-maScroll mid|bottom`.
        .task {
            guard let to = UserDefaults.standard.string(forKey: "maScroll") else { return }
            try? await Task.sleep(for: .milliseconds(900))
            proxy.scrollTo(to, anchor: .top)
        }
        #endif
        }
        .background(PRGround().ignoresSafeArea())
    }

    // MARK: - The Pára face

    private var paraToday: String { maDayString(Date()) }
    private var paraSelected: String { pastDay.map(maDayString) ?? paraToday }

    private var paraFace: some View {
        let week = NaploWeek.days(today: paraToday, selected: paraSelected) { _ in false }
        return PRPage(tone: .ma, title: "Ma", day: Para.headerDay(paraSelected, today: paraToday),
                      week: week.map { d in
                          VKWeekDay(date: d.id, letter: d.letter, number: d.number, isToday: d.isToday, isSelected: d.isSelected,
                                    mark: .none, accessibility: "\(d.letter) \(d.number)." + (d.isToday ? " Ma." : "") + (d.isFuture ? " Még nem jött el." : ""))
                      },
                      disabledDays: Para.future(week),
                      onPickDay: { pick(testNoon($0)) },
                      onWeek: { pick(testNoon(NaploWeek.shift(paraSelected, weeks: $0, today: paraToday))) },
                      onCalendar: { calendarOpen = true }, onToday: { pick(nil) }, scrollTo: $paraScroll) {
            ParaMaScores(rings: dailyScores(brief), waiting: waiting, disabled: pastDay != nil, onScore: onScore).id("top").prArrive(0)
            if waiting { ParaMaPlaceholder().transition(.opacity) }
            ForEach(sections, id: \.self) { paraSection($0) }
            if brief == nil, !waiting, pastDay == nil, problemNote == nil { paraEmpty(napEmptyState(link)) }
        }
        .sheet(isPresented: $paraMessageOpen) { paraMessagePage }
        .onChange(of: pastDay) { _, d in
            // only a day this page picked itself goes back to the shared day: a future day another page holds
            // (Edzés shows the coming days) reads here as today and must not be overwritten by it
            let picked = d.map(maDayString)
            let shown = sharedDay?.picked.flatMap { $0 < paraToday ? $0 : nil }
            if picked != shown { sharedDay?.picked = picked }
        }
        .onChange(of: sharedDay?.picked, initial: true) { _, d in
            let want = d.flatMap { $0 < paraToday ? $0 : nil }
            if want != pastDay.map(maDayString) { pick(want.flatMap(testNoon)) }
        }
        #if DEBUG
        // Simulator review: `-maScroll mid|bottom|szokasok|rutin`.
        .task {
            guard let to = UserDefaults.standard.string(forKey: "maScroll") else { return }
            try? await Task.sleep(for: .milliseconds(900))
            paraScroll = to
        }
        #endif
    }

    @ViewBuilder private var paraMessagePage: some View {
        if let brief {
            let head = maiCopy(brief, .forma).headline
            let text = brief.brief.map(\.text).joined(separator: " ")
            ParaMaMessagePage(title: head.isEmpty ? "Atlas üzenete" : head, text: text.isEmpty ? "Még gyűjtöm a mai képet." : text,
                              time: maClock(brief.generatedAt), today: pastDay == nil, yesterday: yesterdayReview?.preview,
                              onYesterday: {
                                  paraMessageOpen = false
                                  let review = yesterdayReview
                                  Task { try? await Task.sleep(for: .milliseconds(450)); yesterdayOpen = review }
                              },
                              onChat: { paraMessageOpen = false; onChat() },
                              onClose: { paraMessageOpen = false })
                .vkSheetStyle([.large])
        }
    }

    @ViewBuilder private func paraSection(_ s: MaSection) -> some View {
        switch s {
        case .problem:
            if let note = problemNote {
                PRTile(.glass) {
                    PRProblem(note) { if let day = pastDay { pick(day) } else { Task { await morning?.load(date: Date()) } } }
                }
            }
        case .boop:
            if let brief {
                let head = maiCopy(brief, .forma).headline
                ParaMaMessageRow(title: head.isEmpty ? "Atlas üzenete" : head) { paraMessageOpen = true }
                    .id("scene").prArrive(1)
            }
        case .napCarousel:
            if let brief {
                ParaMaDay(brief: brief, kajaPoints: pastDay == nil ? kaja?.score : nil, today: pastDay == nil,
                          health: pastDay == nil ? MaHealthFacts(vitals: vitals, suly: sulyStore?.snapshot, brief: morning?.brief) : nil,
                          onKaja: { onRoom(RoomEntry(.fuel)) }, onSport: { onTab(.edzes) }, onHealth: { onTab(.test) })
                    .id("mid").prArrive(2)
                    .task(id: sulyStore != nil) {
                        // the scale's values count too: read once, after the page has settled (never at launch itself)
                        try? await Task.sleep(for: .seconds(2))
                        guard !Task.isCancelled else { return }
                        await sulyStore?.load()
                    }
            }
        case .timeline:
            if let brief { ParaMaTimeline(entries: dayTimeline(brief), brief: brief).id("bottom") }
        case .rutinCard:
            if let state = rutinState {
                ParaRutinCard(state: state, overview: evadStore?.overview) {
                    switch state {
                    case .planned, .active: rutinZoom = "rutin-card"; rutinPage = true
                    default: rutinLaunch = rutin?.startLaunch()
                    }
                }
                .vkZoomSource("rutin-card", radius: PR.radius)
            }
        case .szakertok:
            if let szakertok { ParaSzakertokRow(store: szakertok).id("szakertok") }
        case .szokasok:
            if let szokasok {
                ParaSzokasokCard(store: szokasok, onOpenRoom: { szokasokRoom = true },
                                 onOpenWizard: { szokasWizard = SzWizardLaunch.new(szokasok) },
                                 onOpenLog: { onRoom($0.room) })
                    .id("szokasok")
            }
        case .tanulas:
            if let aHeted, aHeted.cardOpen {
                ParaHetedTile(store: aHeted, onOpen: onHeted).vkZoomSource(ShellPage.aHeted, radius: PR.radius).id("heted")
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            } else if let card = testadatok?.card {
                ParaTanulasTile(card: card, onOpen: onHeti, onDismiss: { Task { await testadatok?.dismissCard() } })
                    .vkZoomSource(ShellPage.testadatok(.het), radius: PR.radius)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            }
        case .rutinScene:
            if let o = evadStore?.overview {
                ParaRutinTile(overview: o) { rutinZoom = "rutin-scene"; rutinPage = true }
                    .vkZoomSource("rutin-scene", radius: PR.radius).id("rutin")
            }
        }
    }

    private func paraEmpty(_ state: NapEmptyState) -> some View {
        let copy = napCopy(state)
        return PRTile(.porcelain) {
            VStack(alignment: .leading, spacing: 12) {
                Text(copy.title).font(.prHeadline).prInk(1).accessibilityAddTraits(.isHeader)
                Text(copy.sentence).font(.prBody).prInk(2).fixedSize(horizontal: false, vertical: true)
                if let action = copy.action {
                    PRPill(action, wide: true) {
                        switch state {
                        case .notConnected: connecting = true
                        case .offline, .syncFailed: Task { await link?.syncNow() }
                        default: break
                        }
                    }
                }
            }
        }
    }

    private func loadFood() async {
        guard let food else { return }
        async let k = try? food.kajaDay(on: Date(), week: false)
        await etel.loadDay(food: food, now: Date())
        kaja = await k
    }

    // MARK: - Hero: date, greeting, profile, the three rings

    private var hero: some View {
        VStack(alignment: .leading, spacing: 22) {
            header
            HStack(alignment: .top, spacing: 4) {
                ForEach(dailyScores(brief)) { ring in
                    Button { onScore(ring.kind) } label: {
                        MaDialScore(ring: ring, waiting: waiting)
                    }
                    .buttonStyle(.plain)
                    .vkZoomSource(ShellPage.score(ring.kind))
                    .accessibilityHint("Megnyitja a \(ring.kind.title) részleteit")
                    .disabled(pastDay != nil)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 26)
        .background { VKHeroPanel(tone: brief == nil ? .nodata : .ma) }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            // the app's calendar button, top-left on every tab (owner 2026-12-07, `.288.15`) — replaces the 14-day menu
            VKCalendarButton { calendarOpen = true }
            VStack(alignment: .leading, spacing: 10) {
                // only the date, capitalised (owner 2026-12-10, `.346`): no „Ma" label, no greeting
                Text(maHeadDate(pastDay ?? Date())).font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityLabel(pastDay == nil ? "Ma, \(maDateLabel(Date()))" : maDateLabel(pastDay!))
                if pastDay != nil {
                    Button("Vissza a mai napra") { pick(nil) }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .glassEffect(.regular.interactive(), in: .capsule)
                        .padding(.top, 8)
                }
            }
            Spacer()
            Button(action: openAccount) {
                Image(systemName: "person.crop.circle").font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                    .frame(width: 44, height: 44)
                    .glassEffect(.regular.interactive(), in: .circle)
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Fiók")
        }
        .padding(.top, 6)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    private func pick(_ day: Date?) {
        // today picked from the calendar = back to the live day (the store's brief)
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

    // MARK: - Cards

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
            }
        case .problem:
            if let note = problemNote { problemCard(note) }
        case .boop:
            if let brief { boopScene(brief) }
        case .szakertok:
            if let szakertok { SzakertokRow(store: szakertok).id("szakertok") }
        case .szokasok:
            if let szokasok {
                SzokasokMaCard(store: szokasok, onOpenRoom: { szokasokRoom = true },
                               onOpenWizard: { szokasWizard = SzWizardLaunch.new(szokasok) },
                               onOpenLog: { onRoom($0.room) })
                    .id("szokasok")
            }
        case .tanulas:
            if let aHeted, aHeted.cardOpen {
                AHetedMaScene(store: aHeted, onOpen: onHeted).vkZoomSource(ShellPage.aHeted).id("heted")
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            } else if let card = testadatok?.card {
                MaTanulasScene(card: card, onOpen: onHeti, onDismiss: { Task { await testadatok?.dismissCard() } })
                    .vkZoomSource(ShellPage.testadatok(.het))
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            }
        case .rutinScene:
            if let o = evadStore?.overview { MaRutinScene(overview: o) { rutinZoom = "rutin-scene"; rutinPage = true }.vkZoomSource("rutin-scene").id("rutin") }
        case .napCarousel:
            if let brief {
                MaNapCarousel(brief: brief, kajaPoints: pastDay == nil ? kaja?.score : nil, today: pastDay == nil,
                              vitals: pastDay == nil ? vitals : nil, onKaja: { onRoom(RoomEntry(.fuel)) },
                              onSport: { onTab(.edzes) }, onHealth: { onTab(.test) }).id("mid")
            }
        case .timeline:
            if let brief { MaTimeline(entries: dayTimeline(brief), brief: brief).id("bottom") }
        }
    }

    /// Boop's message as the page's first full-width scene, with the „Boop a tegnapodról" row under it.
    private func boopScene(_ brief: Brief) -> some View {
        let head = maiCopy(brief, .forma).headline
        let text = brief.brief.map(\.text).joined(separator: " ")
        let row = yesterdayReview.map {
            VKBoopCardRow(title: "Boop a tegnapodról", subtitle: $0.preview,
                          hint: "Megnyitja Boop rövid értékelését a tegnapi napról")
        }
        return MaBoopScene(title: head.isEmpty ? "Boop üzenete" : head,
                           text: text.isEmpty ? "Még gyűjtöm a mai képet." : text,
                           time: maClock(brief.generatedAt), today: pastDay == nil, row: row,
                           onRow: { yesterdayOpen = yesterdayReview }, onOpen: onChat)
            .padding(.horizontal, -16).id("scene")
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
        return offline ? "Nincs net — amint visszajön, betöltöm a napot." : "Most nem érem el Boopot."
    }

    /// No brief yet (not connected, first sync, learning, no calendar): the Nap page's state, in the kit's card.
    private func emptyCard(_ state: NapEmptyState) -> some View {
        let copy = napCopy(state)
        return VKCard(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                Text(copy.title).font(.headline).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                Text(copy.sentence).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                if let action = copy.action {
                    Button(action) {
                        switch state {
                        case .notConnected: connecting = true
                        case .offline, .syncFailed: Task { await link?.syncNow() }
                        default: break
                        }
                    }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    .padding(.horizontal, 16).frame(minHeight: 44)
                    .background(Capsule().fill(VK.ink.opacity(0.12)))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func problemCard(_ note: String) -> some View {
        VKCard(padding: 16) {
            HStack(spacing: 10) {
                Image(systemName: "wifi.exclamationmark").foregroundStyle(VK.ink3).accessibilityHidden(true)
                Text(note).font(.subheadline).foregroundStyle(VK.ink2)
                Spacer(minLength: 8)
                Button("Újra") {
                    if let day = pastDay { pick(day) } else { Task { await morning?.load(date: Date()) } }
                }
                .font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
            }
        }
    }
}


extension ScoreRing {
    /// The dial's state: no data, or a value (`.288.15`).
    var dialState: VKDialState {
        percent == nil ? .nodata : .normal
    }
    var dialHue: VKHue {
        switch kind {
        case .terheles: .terheles
        case .regeneracio: .regeneracio
        case .alvas: .alvas
        }
    }
    /// The Terhelés target band on the dial's 0–100 scale.
    var dialBand: ClosedRange<Double>? {
        band.map { b in
            let lo = Double(min(max(b.lowerBound, 0), 100)), hi = Double(min(max(b.upperBound, 0), 100))
            return lo...max(lo, hi)
        }
    }
    var dialText: String? { percent.map { "\($0)" } }
}

/// One of Ma's three daily scores: the app's dial (`VKDialRing`, owner 2026-12-07) with its name and caption under it.
/// Replaces the kit's `VKScoreRing` here; the Terhelés band lights the dial's rim, over 100 % a bright bar at its end.
struct MaDialScore: View {
    let ring: ScoreRing
    var size: CGFloat = 100
    /// The first brief is on its way: a bone instead of „Nincs mai adat”.
    var waiting = false

    var body: some View {
        VStack(spacing: 10) {
            VKDialRing(value: ring.percent.map(Double.init), word: nil, hue: ring.dialHue, band: ring.dialBand,
                       state: ring.dialState, size: size, endLabels: false, valueText: ring.dialText,
                       accessibilityName: ring.kind.title, over: ring.over)
            VStack(spacing: 2) {
                Text(ring.kind.title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
                if waiting { VKBone(62, height: 10).vkShimmer().padding(.top, 4) } else {
                Text(ring.caption).font(.caption).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(waiting ? "\(ring.kind.title), töltöm" : ring.accessibility)
    }
}

/// „dec. 7., hétfő".
func maDateLabel(_ date: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "hu_HU")
    f.dateFormat = "MMM d., EEEE"
    return f.string(from: date)
}

/// The Ma head's date, every word capitalised: „Dec. 7., Hétfő" (owner 2026-12-10, `.346`).
func maHeadDate(_ date: Date) -> String {
    maDateLabel(date).split(separator: " ").map { w in w.prefix(1).uppercased() + w.dropFirst() }.joined(separator: " ")
}

/// "yyyy-MM-dd" in the device's zone, Gregorian (the wire's day).
func maDayString(_ date: Date) -> String {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = .current
    let c = cal.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
}

/// "07:42" in the device's zone.
func maClock(_ date: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "hu_HU")
    f.dateFormat = "HH:mm"
    return f.string(from: date)
}
