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
    /// The week the shared strip shows (any day of it), and the day every main page follows (mezo-r36n9.429).
    @State private var weekAnchor = Date()
    @Environment(AtlasDay.self) private var atlasDay: AtlasDay?
    /// „Boop a tegnapodról” sheet (`mezo-r36n9.327`).
    @State private var yesterdayOpen: DayReview?
    /// Atlas's story page, opened from the morning card (text diet round 2).
    @State private var storyOpen = false

    private var waiting: Bool { brief == nil && (ReviewSwitch.holdLoading || morning?.loading ?? false || (pastDay != nil && !pastFailed)) }
    private var brief: Brief? { ReviewSwitch.holdLoading ? nil : pastDay == nil ? morning?.brief : pastBrief }

    var body: some View {
        ScrollViewReader { proxy in
        RZPage(tone: .ma, header: headerSpec, week: weekStrip, refresh: { await refresh() }) {
            hero.id("top")
            if waiting { MaPlaceholderCards().transition(.opacity) }
            ForEach(sections, id: \.self) { section($0) }
            if brief == nil, !waiting, pastDay == nil, problemNote == nil {
                emptyCard(napEmptyState(link))
            }
        }
        #if DEBUG
        // Simulator review: `-maScroll mid|bottom`.
        .task {
            guard let to = UserDefaults.standard.string(forKey: "maScroll") else { return }
            try? await Task.sleep(for: .milliseconds(900))
            proxy.scrollTo(to, anchor: .top)
        }
        #endif
        }
        .onChange(of: atlasDay?.picked, initial: true) { _, day in adopt(day) }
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
        .navigationDestination(isPresented: $storyOpen) {
            if let brief { MaAtlasStoryPage(story: story(brief), review: yesterdayReview, onChat: onChat).vkPage() }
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
        // Simulator review: `-maStory YES` opens Atlas's story page.
        .task {
            guard UserDefaults.standard.bool(forKey: "maStory") else { return }
            try? await Task.sleep(for: .milliseconds(900))
            storyOpen = true
        }
        #endif
    }

    private func loadFood() async {
        guard let food else { return }
        async let k = try? food.kajaDay(on: Date(), week: false)
        await etel.loadDay(food: food, now: Date())
        kaja = await k
    }

    // MARK: - Hero: date, greeting, profile, the three rings

    /// The crest (reference, middle phone): the Regeneráció score as the rose-gold jewel in the centre with its caption
    /// as the serif statement, a copper ornament, then Terhelés and Alvás as two pearl capsule satellites. Each opens
    /// its own score page, as before.
    @Environment(\.dynamicTypeSize) private var typeSize

    private var hero: some View {
        let rings = dailyScores(brief)
        let lead = rings.first { $0.kind == .regeneracio }
        let sides = rings.filter { $0.kind != .regeneracio }
        return VStack(spacing: 22) {
            if let lead { scoreButton(lead) { MaCrestScore(ring: lead, waiting: waiting) } }
            RZOrnament()
            let pair = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
            pair {
                ForEach(sides) { ring in scoreButton(ring) { MaSatelliteScore(ring: ring, waiting: waiting) } }
            }
            // the Intelligence programme's one call to action lands here; design preview only (`-atlasIntel YES`)
            if AtlasIntelPreview.on, pastDay == nil { MaIntelAction() }
        }
        .padding(.top, 6)
    }

    private func scoreButton<L: View>(_ ring: ScoreRing, @ViewBuilder label: () -> L) -> some View {
        Button { onScore(ring.kind) } label: { label() }
            .buttonStyle(RZPress(scale: 0.96))
            .vkZoomSource(ShellPage.score(ring.kind))
            .accessibilityHint("Megnyitja a \(ring.kind.title) részleteit")
            .disabled(pastDay != nil)
    }

    private var headerSpec: RZHeaderSpec {
        RZHeaderSpec(title: "Ma", dateLine: AtlasWeek.dateLine(pastDay ?? Date()), isToday: pastDay == nil,
                     onCalendar: { calendarOpen = true }, onToday: { pick(nil) }, onAccount: openAccount)
    }

    /// The shared week: any day up to today can be opened; a swipe goes back a week (never past the current one).
    private var weekStrip: RZWeekStrip {
        RZWeekStrip(days: AtlasWeek.days(weekOf: weekAnchor, selected: pastDay ?? Date(), latest: Date()),
                    accent: RZTone.ma.accent,
                    onPick: { id in if let d = AtlasWeek.date(id) { pick(d) } },
                    onShift: { dir in
                        if let to = AtlasWeek.shifted(weekAnchor, by: dir, latest: Date()) { withAnimation(RZMotion.component) { weekAnchor = to } }
                    })
    }

    /// Another main page picked a day: follow it when Ma can show it (today or any earlier day).
    private func adopt(_ ymd: String?) {
        guard ymd != pastDay.map(maDayString) else { return }
        let day = ymd.flatMap(AtlasWeek.date)
        if let day, day > Date() { return }
        pick(day)
    }

    private func refresh() async {
        if let day = pastDay { pick(day); return }
        await morning?.load(date: Date())
        await vitals?.load()
        await loadFood()
    }

    private func pick(_ day: Date?) {
        // today picked from the calendar = back to the live day (the store's brief)
        let day = day.flatMap { Calendar.current.isDateInToday($0) ? nil : $0 }
        pastDay = day
        pastBrief = nil
        pastFailed = false
        weekAnchor = day ?? Date()
        if atlasDay?.picked != day.map(maDayString) { atlasDay?.picked = day.map(maDayString) }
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
            if AtlasIntelPreview.on, pastDay == nil { MaDiscoveryCard() }   // design preview only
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

    /// Atlas's morning card: a plain photo card with „Ma” and the chat pill; the card opens his story page.
    private func boopScene(_ brief: Brief) -> some View {
        let st = story(brief)
        return MaBoopScene(message: st.text, onOpen: onChat, onStory: { storyOpen = true })
            .id("scene")
    }

    private func story(_ brief: Brief) -> MaAtlasStory {
        let head = maiCopy(brief, .forma).headline
        let text = brief.brief.map(\.text).joined(separator: " ")
        return MaAtlasStory(title: head.isEmpty ? "Atlas üzenete" : head,
                            text: text.isEmpty ? "Még gyűjtöm a mai képet." : text,
                            time: maClock(brief.generatedAt), today: pastDay == nil)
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

    /// No brief yet (not connected, first sync, learning, no calendar): the Nap page's state, in the kit's card.
    private func emptyCard(_ state: NapEmptyState) -> some View {
        let copy = napCopy(state)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                RZMedal("sunrise", size: 44, style: .cocoa)
                Text(copy.title).font(RZType.title).foregroundStyle(RZ.ink).accessibilityAddTraits(.isHeader)
            }
            Text(copy.sentence).font(.subheadline).foregroundStyle(RZ.ink2).fixedSize(horizontal: false, vertical: true)
            if let action = copy.action {
                RZPillButton(action, style: .primary, fill: false) {
                    switch state {
                    case .notConnected: connecting = true
                    case .offline, .syncFailed: Task { await link?.syncNow() }
                    default: break
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .rzPane()
    }

    private func problemCard(_ note: String) -> some View {
        HStack(spacing: 12) {
            RZMedal("wifi.exclamationmark", size: 36, style: .cocoa)
            Text(note).font(.subheadline).foregroundStyle(RZ.ink2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            RZPillButton("Újra", style: .secondary, fill: false) {
                if let day = pastDay { pick(day) } else { Task { await morning?.load(date: Date()) } }
            }
        }
        .rzPane(padding: 12, lift: .flat)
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

/// The day's verdict: the rose-gold jewel (Regeneráció) in the middle of the page, the eyebrow and its caption as the
/// serif statement under it. The Terhelés band lights the rim; over 100 % a „100+” tag sits by the jewel.
struct MaCrestScore: View {
    let ring: ScoreRing
    /// The first brief is on its way: a bone instead of „Nincs mai adat”.
    var waiting = false

    var body: some View {
        VStack(spacing: 10) {
            RZGaugeMedal(value: ring.fraction, text: ring.dialText ?? "–", hue: ring.dialHue.strong, hue2: ring.dialHue.light,
                         band: ring.dialBand.map { ($0.lowerBound / 100)...($0.upperBound / 100) }, size: 196)
                .overlay(alignment: .topTrailing) {
                    if ring.over { RZTag("100+", color: ring.dialHue.text).offset(x: 4, y: -2) }
                }
            Text(ring.kind.title).rzLabel(RZ.copperText, tracking: 2.4).padding(.top, 6)
            if waiting { VKBone(150, height: 14).vkShimmer().padding(.top, 4) } else {
                Text(ring.caption).font(RZType.page).foregroundStyle(RZ.ink)
                    .multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.7)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(waiting ? "\(ring.kind.title), töltöm" : ring.accessibility)
    }
}

/// Terhelés and Alvás: a small coin, the name and its caption on a pearl capsule.
struct MaSatelliteScore: View {
    let ring: ScoreRing
    var waiting = false

    var body: some View {
        HStack(spacing: 10) {
            RZGaugeMedal(value: ring.fraction, text: ring.dialText ?? "–", hue: ring.dialHue.strong, hue2: ring.dialHue.light,
                         band: ring.dialBand.map { ($0.lowerBound / 100)...($0.upperBound / 100) }, size: 60)
                .overlay(alignment: .topTrailing) {
                    if ring.over { RZTag("100+", color: ring.dialHue.text).fixedSize().offset(x: 8, y: -6) }
                }
            VStack(alignment: .leading, spacing: 2) {
                Text(ring.kind.title).font(RZType.rowTitle).foregroundStyle(RZ.ink).lineLimit(1).minimumScaleFactor(0.7)
                if waiting { VKBone(48, height: 10).vkShimmer().padding(.top, 3) }
                else if !(ring.kind == .terheles && ring.dialBand != nil) {
                    // text diet (owner 2026-12-14): the target band on the coin says „Mai cél 20–40 %"; VoiceOver keeps it
                    Text(ring.caption).font(.caption).foregroundStyle(RZ.ink2).multilineTextAlignment(.leading)
                        .lineLimit(2).minimumScaleFactor(0.85)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, 8).padding(.trailing, 14).padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
        .background { RZPaneShape(radius: 40, lift: .raised) }
        .contentShape(Capsule())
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
