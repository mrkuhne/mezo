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
    /// The layout exploration (mezo-r36n9.415): the composition picked on the look switcher; the page is rebuilt on a change.
    @AppStorage(MaLayout.storageKey) private var layoutRaw = MaLayout.standard.rawValue
    /// The dial row's width: the open form sizes its dials from it.
    @State private var dialsWidth: CGFloat = 361

    private var waiting: Bool { brief == nil && (ReviewSwitch.holdLoading || morning?.loading ?? false || (pastDay != nil && !pastFailed)) }
    private var brief: Brief? { ReviewSwitch.holdLoading || ReviewSwitch.maState == "empty" ? nil : pastDay == nil ? morning?.brief : pastBrief }

    var body: some View {
        let _ = (MaLayout.stored = MaLayout.parse(layoutRaw) ?? .standard)
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: grafit ? 0 : VK.gap) {
                hero.id("top")
                VStack(spacing: grafit ? 24 : MaLayout.explores ? 22 : VK.gap) {
                    if waiting { MaPlaceholderCards().transition(.opacity) }
                    ForEach(sections, id: \.self) { s in
                        // Graphite: open sections divided by hairlines (the message follows the gauges unbroken)
                        if grafit, s != .boop, s != sections.first { GRRule() }
                        section(s).maArrive()
                    }
                    if brief == nil {
                        if !waiting, pastDay == nil, problemNote == nil {
                            emptyCard(napEmptyState(link))
                        }
                    }
                }
                .padding(.horizontal, grafit ? GR.margin : 16)
            }
            .padding(.bottom, 170)   // room for the Boop bar and the tab bar
            // the explored layouts: one wandering line behind every block, at its own scroll rate
            .background(alignment: .top) { if MaLayout.explores, !grafit { ATThread() } }
            .atParallaxContours(VKLook.current.atlas && !grafit)
            .id(layoutRaw)
        }
        .scrollIndicators(.hidden)
        .atCalmWhileScrolling()
        #if DEBUG
        // Simulator review: `-maScroll mid|bottom`.
        .task {
            guard let to = UserDefaults.standard.string(forKey: "maScroll") else { return }
            try? await Task.sleep(for: .milliseconds(900))
            proxy.scrollTo(to, anchor: .top)
            // Rutin and Szakértők arrive with their own stores: they are not in the page yet at the first try
            try? await Task.sleep(for: .milliseconds(1500))
            proxy.scrollTo(to, anchor: .top)
        }
        #endif
        }
        .background {
            if grafit {
                GR.canvas.ignoresSafeArea()
            } else if VKLook.current.atlas {
                ATBackground(contours: false).overlay(alignment: .top) { if VKLook.current.rich { MaPageHeaderArt() } }
            } else { VK.ground.ignoresSafeArea() }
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

    private func loadFood() async {
        guard let food else { return }
        async let k = try? food.kajaDay(on: Date(), week: false)
        await etel.loadDay(food: food, now: Date())
        kaja = await k
    }

    // MARK: - Hero: date, greeting, profile, the three rings

    private var grafit: Bool { VKLook.current.grafit }

    /// Graphite: the head, a hairline, the three open gauges — on the bare canvas.
    private var grHero: some View {
        VStack(alignment: .leading, spacing: 14) {
            MaGrHeader(pastDay: pastDay, onAccount: openAccount, onCalendar: { calendarOpen = true }, onToday: { pick(nil) })
            GRRule()
            MaGrGauges(rings: dailyScores(brief), waiting: waiting, enabled: pastDay == nil, onScore: onScore)
                .padding(.top, 4)
        }
        .padding(.horizontal, GR.margin)
        .zIndex(1)
    }

    @ViewBuilder private var hero: some View {
        if grafit { grHero } else { heroClassic }
    }

    private var heroClassic: some View {
        VStack(alignment: .leading, spacing: 22) {
            header
            dials
        }
        .padding(.horizontal, 16)
        .padding(.bottom, MaLayout.form(.dials) == .card ? 26 : 12)
        .background { VKHeroPanel(tone: brief == nil ? .nodata : .ma) }
    }

    /// The three daily scores: in a row on the ground (the control), larger and carrying their own names on the
    /// open canvas, or gathered into one module.
    @ViewBuilder private var dials: some View {
        let rings = dailyScores(brief)
        switch MaLayout.form(.dials) {
        case .card:
            // floating instruments: three equal dials in one line on the ground, their labels outside
            ATInstrumentRow { ForEach(rings) { dial($0) } }
        case .open:
            let size = min(126, max(92, (dialsWidth - 16) / 3))
            HStack(alignment: .top, spacing: 8) {
                ForEach(Array(rings.enumerated()), id: \.element.id) { i, ring in
                    // the middle dial sits a little lower: three stations on one line, not three boxes in a row
                    dial(ring, size: size, named: true).padding(.top, i == 1 ? 16 : 0)
                }
            }
            .background {
                ATFlowLines(colors: [AT.ocean.opacity(0.0), AT.ocean.opacity(0.30), AT.forest.opacity(0.34), AT.teal.opacity(0.0)],
                            lines: 7, seed: 4.2, lineWidth: 0.7, centre: 0.40, spread: 0.16, fill: 0.03)
                    .padding(.horizontal, -16)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { dialsWidth = $0 }
        case .module:
            // the foot keeps a long caption clear of the zoom source's rounded corners on the narrowest phone
            HStack(alignment: .top, spacing: 0) { ForEach(rings) { dial($0, size: 86, foot: 10) } }
                .padding(.top, 4)
                .atTile(.calm, lean: .top, padding: 10) { MaPlate.dialsModule }
        }
    }

    private func dial(_ ring: ScoreRing, size: CGFloat = 100, named: Bool = false, foot: CGFloat = 0) -> some View {
        Button { onScore(ring.kind) } label: {
            MaDialScore(ring: ring, size: size, waiting: waiting, named: named).padding(.bottom, foot)
        }
        .buttonStyle(.plain)
        .vkZoomSource(ShellPage.score(ring.kind))
        .accessibilityHint("Megnyitja a \(ring.kind.title) részleteit")
        .disabled(pastDay != nil)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            // the app's calendar button, top-left on every tab (owner 2026-12-07, `.288.15`) — replaces the 14-day menu
            VKCalendarButton { calendarOpen = true }
            VStack(alignment: .leading, spacing: 10) {
                // only the date, capitalised (owner 2026-12-10, `.346`): no „Ma" label, no greeting
                Text(maHeadDate(pastDay ?? Date()))
                    .font(VKLook.current.atlas ? ATType.display(20, .demi, relativeTo: .title3) : .title3.weight(.semibold))
                    .foregroundStyle(VK.ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityLabel(pastDay == nil ? "Ma, \(maDateLabel(Date()))" : maDateLabel(pastDay!))
                if pastDay != nil {
                    // the whole capsule answers, on 44 pt (it used to be the words only)
                    Button { pick(nil) } label: {
                        Text("Vissza a mai napra").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .atTouch(vertical: 4)
                    }
                    .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: .capsule)
                        .padding(.top, 8)
                }
            }
            Spacer()
            Button(action: openAccount) {
                Image(systemName: VKLook.current.atlas ? "person" : "person.crop.circle")
                    .font(.title3.weight(VKLook.current.atlas ? .regular : .semibold)).foregroundStyle(VK.ink)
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
            VKBoopCardRow(title: "Atlas a tegnapodról", subtitle: $0.preview,
                          hint: "Megnyitja Atlas rövid értékelését a tegnapi napról")
        }
        if grafit {
            return AnyView(MaGrNarrative(title: head.isEmpty ? "Atlas üzenete" : head,
                                         text: text.isEmpty ? "Még gyűjtöm a mai képet." : text,
                                         time: maClock(brief.generatedAt), today: pastDay == nil, row: row,
                                         onRow: { yesterdayOpen = yesterdayReview }, onOpen: onChat).id("scene"))
        }
        return AnyView(MaBoopScene(title: head.isEmpty ? "Atlas üzenete" : head,
                           text: text.isEmpty ? "Még gyűjtöm a mai képet." : text,
                           time: maClock(brief.generatedAt), today: pastDay == nil, row: row,
                           onRow: { yesterdayOpen = yesterdayReview }, onOpen: onChat)
            .padding(.horizontal, -16).id("scene"))
    }


    private var yesterdayReview: DayReview? {
        guard pastDay == nil, let dayReviews else { return nil }
        return dayReviews.review(for: dayReviews.yesterday)
    }

    private var problemNote: String? {
        if let review = ReviewSwitch.maState, review != "empty" { return review == "offline" ? "Nem frissült — nincs net." : "Nem frissült." }
        if pastDay != nil { return pastFailed ? "Ezt a napot most nem érem el." : nil }
        guard let morning, let problem = morning.problem else { return nil }
        let offline = problem == .offline
        if morning.brief != nil { return offline ? "Nem frissült — nincs net." : "Nem frissült." }
        return offline ? "Nincs net — amint visszajön, betöltöm a napot." : "Most nem érem el Atlast."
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
    /// The dial carries its own name inside (the open canvas): only the caption stands under it.
    var named = false

    var body: some View {
        // with no value there is no word in the dial: the name then stays under it
        let inside = named && ring.percent != nil
        let dial = VKDialRing(value: ring.percent.map(Double.init), word: inside ? ring.kind.title : nil, hue: ring.dialHue, band: ring.dialBand,
                              state: ring.dialState, size: size, endLabels: false, valueText: ring.dialText,
                              accessibilityName: ring.kind.title, over: ring.over, wordScale: inside ? 0.105 : 0.08)
        Group {
            if inside {
                VStack(spacing: 6) { dial; note }
            } else {
                // the instrument of the shared kit: the dial, its name under it, one quiet line
                ATInstrument(ring.kind.title) { dial } note: { note }
            }
        }
        .frame(maxWidth: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(waiting ? "\(ring.kind.title), töltöm" : ring.accessibility)
    }
}

extension MaDialScore {
    /// The quiet line under the dial: its caption, or a bone while the first brief is on its way.
    @ViewBuilder fileprivate var note: some View {
        if waiting { VKBone(62, height: 10).vkShimmer().padding(.top, 4) } else { ATInstrumentNote(ring.caption) }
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
