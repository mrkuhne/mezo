import SwiftUI
import BoopCore
import BoopDesign

/// **Ma in Porcelán** (experiment mezo-r36n9.438): what do I need to know today? The same data, stores, section
/// rule (`maSections`) and routes as `MaPage` — only the composition is new:
/// Glance = the shared header, the Regeneráció dial on its plate with Terhelés and Alvás beside it, Atlas's verdict;
/// Explore = the day's three doors (Étel, Mozgás, Egészség), habits, the Rutin, the experts, the day's timeline.
/// The selected day is the shell's (`PCChromeState.day`), so all five pages look at the same day.
struct PMaPage: View {
    let onScore: (ScoreKind) -> Void
    let onTab: (VKTab) -> Void
    let onRoom: (RoomEntry) -> Void
    let onChat: () -> Void
    var onHeti: () -> Void = {}
    var onHeted: () -> Void = {}
    /// The Étel main page (Porcelán's fifth tab).
    var onEtel: () -> Void = {}

    @Environment(PCChromeState.self) private var chrome: PCChromeState?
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
    @Environment(SzakertokStore.self) private var szakertok: SzakertokStore?
    @Environment(HabitStore.self) private var szokasok: HabitStore?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var szokasokRoom = false
    @State private var szokasWizard: SzWizardLaunch?
    @State private var rutinLaunch: RutinLaunch?
    @State private var rutinPage = false
    @State private var rutinZoom = "rutin-card"
    @State private var connecting = false
    @State private var kaja: KajaDay?
    @State private var pastBrief: Brief?
    @State private var pastFailed = false
    @State private var calendarOpen = false
    @State private var yesterdayOpen: DayReview?

    /// A past day picked on any page; nil = the live day.
    private var pastDay: Date? { chrome?.day }
    private var waiting: Bool { brief == nil && (ReviewSwitch.holdLoading || morning?.loading ?? false || (pastDay != nil && !pastFailed)) }
    private var brief: Brief? { ReviewSwitch.holdLoading ? nil : pastDay == nil ? morning?.brief : pastBrief }

    var body: some View {
        PCPage(tab: .ma, lean: lean) {
            PCHeader(isToday: pastDay == nil, onCalendar: { calendarOpen = true }, onSettings: openAccount,
                     onToday: { pick(nil) })
        } content: {
            PCWeekStrip(days: pcWeek(selected: pastDay ?? Date()), onPick: { pick(pcDate($0)) },
                        onShift: { w in pick(Calendar.current.date(byAdding: .day, value: 7 * w, to: pastDay ?? Date())) })
                .padding(.bottom, -8)
            hero
            if waiting { PMaSkeleton().transition(.opacity) }
            ForEach(sections, id: \.self) { section($0) }
            if brief == nil, !waiting, pastDay == nil, problemNote == nil {
                emptyTile(napEmptyState(link))
            }
        }
        .task(id: vitals != nil) { await vitals?.load() }
        .task { await loadFood() }
        .task(id: chrome?.day) { await loadPast() }
        .task(id: testadatok != nil) { await testadatok?.loadCard() }
        .task(id: aHeted != nil) { await aHeted?.load() }
        .task(id: szakertok != nil) { await szakertok?.load() }
        .task(id: szokasok != nil) { if SzokasokFeature.enabled { await szokasok?.refresh() } }
        // the scale's values count in the health door too: read once the page has settled, never at launch
        .task(id: suly != nil) {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            await suly?.load()
        }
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
        .animation(reduceMotion ? nil : PCMotion.component, value: testadatok?.card)
        .animation(reduceMotion ? nil : PCMotion.component, value: waiting)
        .animation(reduceMotion ? PCMotion.fade : PCMotion.component, value: chrome?.day)
        .onChange(of: scenePhase) { _, p in
            guard p == .active else { return }
            Task {
                await vitals?.load(); await loadFood(); await testadatok?.loadCard(); await aHeted?.load(); await szakertok?.load()
                if SzokasokFeature.enabled { await szokasok?.refresh() }
                if let dayReviews { await dayReviews.load(dayReviews.yesterday, force: true) }
            }
        }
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
            VKCalendarSheet(selected: pastDay ?? Date(), hue: .regeneracio, latest: Date()) { picked in
                calendarOpen = false
                pick(picked)
            }
            .vkSheetStyle()
        }
        #if DEBUG
        .task { if UserDefaults.standard.bool(forKey: "maCalendar") { calendarOpen = true } }
        #endif
    }

    // MARK: - Data

    private func loadFood() async {
        guard let food else { return }
        kaja = try? await food.kajaDay(on: Date(), week: false)
    }

    private func pick(_ day: Date?) { chrome?.pick(day) }

    /// A past day's brief: fetched into the page, never into the store.
    private func loadPast() async {
        pastBrief = nil
        pastFailed = false
        guard let day = pastDay, let morning else { return }
        let ymd = maDayString(day)
        do {
            let b = try await morning.brief(for: ymd)
            if pastDay.map(maDayString) == ymd { pastBrief = b }
        } catch {
            if !Task.isCancelled, pastDay.map(maDayString) == ymd { pastFailed = true }
        }
    }

    /// The ground follows the day: cooler when recovered, warmer when the load runs ahead of it.
    private var lean: PCLean {
        let rings = dailyScores(brief)
        guard let rec = rings.first(where: { $0.kind == .regeneracio })?.percent else { return .balanced }
        let load = rings.first(where: { $0.kind == .terheles })?.percent ?? 50
        return .live(0.5 + Double(min(load, 120) - rec) / 180)
    }

    // MARK: - Hero: the three readings

    private var hero: some View {
        let rings = dailyScores(brief)
        let lead = rings.first { $0.kind == .regeneracio }
        let side = rings.filter { $0.kind != .regeneracio }
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: PC.gap)) : AnyLayout(HStackLayout(spacing: PC.gap))
        return layout {
            if let lead { leadPlate(lead) }
            VStack(spacing: PC.gap) {
                ForEach(side) { sideTile($0) }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func leadPlate(_ ring: ScoreRing) -> some View {
        scoreButton(ring) {
            VStack(spacing: 10) {
                PCDial(value: ring.percent.map(Double.init), hue: ring.pcHue, band: ring.pcBand, size: 148,
                       valueText: ring.percent.map { "\($0)" }, over: ring.over, accessibilityName: ring.kind.title)
                VStack(spacing: 2) {
                    Text(ring.kind.title).font(PCFont.tile).foregroundStyle(PC.ink)
                    caption(ring).multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.vertical, 18).padding(.horizontal, 10)
        }
    }

    private func sideTile(_ ring: ScoreRing) -> some View {
        scoreButton(ring) {
            HStack(spacing: 12) {
                PCDial(value: ring.percent.map(Double.init), hue: ring.pcHue, band: ring.pcBand, size: 62,
                       valueText: ring.percent.map { "\($0)" }, over: ring.over, accessibilityName: ring.kind.title)
                VStack(alignment: .leading, spacing: 2) {
                    Text(ring.kind.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.8)
                    caption(ring)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(12)
        }
    }

    /// Text diet: the verdict („jó formában") and the target („Mai cél 20–40 %") are drawn by the dial's colour and band,
    /// so only Alvás keeps its line — the night's length is data. Every caption stays in the spoken label.
    @ViewBuilder private func caption(_ ring: ScoreRing) -> some View {
        if ring.kind != .alvas { EmptyView() }
        else if waiting { PCBone(width: 62, height: 10).padding(.top, 4) } else {
            Text(ring.caption.replacingOccurrences(of: " %", with: "\u{00A0}%")).font(.caption).foregroundStyle(PC.ink2).lineLimit(2).fixedSize(horizontal: false, vertical: true)
        }
    }

    /// A reading is raised (it opens its page) on the live day, and pressed-in (only to read) on a past day.
    @ViewBuilder private func scoreButton<L: View>(_ ring: ScoreRing, @ViewBuilder label: () -> L) -> some View {
        if pastDay != nil {
            label().background { PCPressed(radius: PC.tileRadius) }
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(ring.accessibility)
        } else {
            Button { onScore(ring.kind) } label: {
                label().background { PCRaised() }.contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
            }
            .buttonStyle(PCPress())
            .vkZoomSource(ShellPage.score(ring.kind), radius: PC.tileRadius)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(waiting ? "\(ring.kind.title), töltöm" : ring.accessibility)
            .accessibilityHint("Megnyitja a \(ring.kind.title) részleteit")
            .accessibilityAddTraits(.isButton)
        }
    }

    // MARK: - Sections (the shipping order and visibility rule)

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
                PMaRutinCard(state: state, overview: evadStore?.overview) {
                    switch state {
                    case .planned, .active: rutinZoom = "rutin-card"; rutinPage = true
                    default: rutinLaunch = rutin?.startLaunch()
                    }
                }
                .vkZoomSource("rutin-card")
            }
        case .problem:
            if let note = problemNote { problemBanner(note) }
        case .boop:
            if let brief { atlasNote(brief) }
        case .szakertok:
            if let szakertok { PMaSzakertokRow(store: szakertok) }
        case .szokasok:
            if let szokasok {
                PMaSzokasokCard(store: szokasok, onOpenRoom: { szokasokRoom = true },
                               onOpenWizard: { szokasWizard = SzWizardLaunch.new(szokasok) },
                               onOpenLog: { onRoom($0.room) })
            }
        case .tanulas:
            if let aHeted, aHeted.cardOpen {
                PMaHetedCard(store: aHeted, onOpen: onHeted).vkZoomSource(ShellPage.aHeted)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            } else if let card = testadatok?.card {
                PMaTanulasCard(card: card, onOpen: onHeti, onDismiss: { Task { await testadatok?.dismissCard() } })
                    .vkZoomSource(ShellPage.testadatok(.het))
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            }
        case .rutinScene:
            if let o = evadStore?.overview {
                PMaRutinScene(overview: o) { rutinZoom = "rutin-scene"; rutinPage = true }.vkZoomSource("rutin-scene")
            }
        case .napCarousel:
            if let brief { dayDoors(brief) }
        case .timeline:
            if let brief { PMaTimeline(entries: dayTimeline(brief), brief: brief) }
        }
    }

    // MARK: - Atlas's verdict

    private func atlasNote(_ brief: Brief) -> some View {
        let head = maiCopy(brief, .forma).headline
        let full = brief.brief.map(\.text).joined(separator: " ")
        // text diet: the headline plus the first sentence; the whole text is spoken and waits behind the chat door
        // the first sentence that says something (a bare greeting such as "Jó reggelt!" is skipped)
        let first: String = {
            var sentences: [String] = []
            var cur = ""
            for ch in full {
                cur.append(ch)
                if ".!?".contains(ch) { sentences.append(cur.trimmingCharacters(in: .whitespacesAndNewlines)); cur = "" }
            }
            let tail = cur.trimmingCharacters(in: .whitespacesAndNewlines)
            if !tail.isEmpty { sentences.append(tail) }
            return sentences.first(where: { $0.count >= 25 }) ?? sentences.first ?? full
        }()
        let clock = maClock(brief.generatedAt)
        return VStack(spacing: PC.gap) {
            PCAtlasNote(title: head.isEmpty ? "Atlas üzenete" : head,
                        text: full.isEmpty ? "Még gyűjtöm a mai képet." : first,
                        stamp: clock,
                        door: "Beszéljük meg", doorSymbol: "bubble.left.and.text.bubble.right.fill", onOpen: onChat)
                .lineLimit(2)
                .accessibilityLabel("Atlas, \(clock). \(head.isEmpty ? "" : head + ". ")\(full.isEmpty ? "Még gyűjtöm a mai képet." : full)")
                .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
            if let review = yesterdayReview {
                Button { yesterdayOpen = review } label: {
                    PCTile(padding: 0) {
                        PCShelfRow(symbol: "clock.arrow.circlepath", hue: .sleep, title: "Atlas a tegnapodról", line: review.preview, opens: true)
                    }
                }
                .buttonStyle(PCPress())
                .accessibilityHint("Megnyitja Atlas rövid értékelését a tegnapi napról")
            }
        }
    }

    private var yesterdayReview: DayReview? {
        guard pastDay == nil, let dayReviews else { return nil }
        return dayReviews.review(for: dayReviews.yesterday)
    }

    // MARK: - The day's doors: Étel, Mozgás, Egészség

    private func dayDoors(_ brief: Brief) -> some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: PC.gap)) : AnyLayout(HStackLayout(alignment: .top, spacing: PC.gap))
        return VStack(alignment: .leading, spacing: 14) {
            PMaEtelDoor(day: brief.day, points: pastDay == nil ? kaja?.score : nil, onOpen: onEtel)
            layout {
                PMaMozgasDoor(brief: brief, today: pastDay == nil, onOpen: { onTab(.edzes) })
                if pastDay == nil {
                    PMaEgeszsegDoor(vitals: vitals, suly: suly, brief: morning?.brief, onOpen: { onTab(.test) })
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Problem and empty

    private var problemNote: String? {
        if pastDay != nil { return pastFailed ? "Ezt a napot most nem érem el." : nil }
        guard let morning, let problem = morning.problem else { return nil }
        let offline = problem == .offline
        if morning.brief != nil { return offline ? "Nem frissült — nincs net." : "Nem frissült." }
        return offline ? "Nincs net — amint visszajön, betöltöm a napot." : "Most nem érem el Atlast."
    }

    private func problemBanner(_ note: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "wifi.exclamationmark").font(.subheadline.weight(.semibold)).foregroundStyle(PC.warmDeep).accessibilityHidden(true)
            Text(note).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Button("Újra") {
                if pastDay != nil { Task { await loadPast() } } else { Task { await morning?.load(date: Date()) } }
            }
            .font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(PC.actionText)
            .frame(minWidth: 44, minHeight: 44)
        }
        .padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: PC.wellRadius, style: .continuous).fill(PC.warmSoft))
    }

    private func emptyTile(_ state: NapEmptyState) -> some View {
        let copy = napCopy(state)
        return VStack(alignment: .leading, spacing: 12) {
            Text(copy.title).font(PCFont.group).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
            Text(copy.sentence).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            if let action = copy.action {
                PCPrimaryButton(action, compact: true) {
                    switch state {
                    case .notConnected: connecting = true
                    case .offline, .syncFailed: Task { await link?.syncNow() }
                    default: break
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(PC.tilePadding)
        .background { PCPressed(radius: PC.tileRadius) }
    }
}

// MARK: - Score → Porcelán

extension ScoreRing {
    var pcHue: PCHue {
        switch kind {
        case .terheles: .load
        case .regeneracio: .recovery
        case .alvas: .sleep
        }
    }
    /// The Terhelés target band on the dial's 0–100 scale.
    var pcBand: ClosedRange<Double>? {
        band.map { b in
            let lo = Double(min(max(b.lowerBound, 0), 100)), hi = Double(min(max(b.upperBound, 0), 100))
            return lo...max(lo, hi)
        }
    }
}

extension PCHue {
    static let protein = PCHue(strong: PC.protein, soft: PC.protein.opacity(0.16), text: PC.ink)
    static let carbs = PCHue(strong: PC.carbs, soft: PC.carbs.opacity(0.18), text: PC.ink)
    static let fat = PCHue(strong: PC.fat, soft: PC.fat.opacity(0.16), text: PC.ink)
}

// MARK: - Skeleton

/// The first brief is on its way: quiet bones in the shape of what comes, never a made-up number.
struct PMaSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) { PCBone(width: 34, height: 34, radius: 17); PCBone(width: 80, height: 11) }
                PCBone(width: 220, height: 18)
                PCBone(height: 12); PCBone(height: 12); PCBone(width: 180, height: 12)
            }
            .padding(PC.tilePadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { PCRaised() }
            PCBone(height: 150, radius: PC.tileRadius)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A nap betöltése folyamatban")
    }
}
