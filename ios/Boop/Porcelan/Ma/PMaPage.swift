import SwiftUI
import BoopCore
import BoopDesign

/// **Ma in Porcelán** (experiment mezo-r36n9.438): what do I need to know today? The same data, stores, section
/// rule (`maSections`) and routes as `MaPage` — only the composition is new:
/// The layout (mezo-r36n9.532): Atlas's message leads, with the button that opens it; the three readings back it up; then
/// what needs attention, the day's two doors (Egészség, the habits card), the reminders, the Rutin, the experts and
/// the day's timeline, inline. Étel and Mozgás have their own tabs.
/// The selected day is the shell's (`PCChromeState.day`), so all five pages look at the same day.
struct PMaPage: View {
    let onScore: (ScoreKind) -> Void
    let onTab: (VKTab) -> Void
    let onRoom: (RoomEntry) -> Void
    let onChat: () -> Void
    /// Opens the chat with a question written in (a message's „Beszéljük meg").
    let onDiscuss: (String) -> Void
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
    @Environment(DayMessageStore.self) private var dayMessages: DayMessageStore?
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
    @Environment(\.accessibilityReduceTransparency) private var solid
    @State private var kaja: KajaDay?
    @State private var pastBrief: Brief?
    @State private var pastFailed = false
    @State private var calendarOpen = false
    @State private var messageOpen = false
    /// The text open on the card. It stays what it is while he reads, also when a newer message arrives or this one is written again.
    @State private var reading: DayMessage?
    // „Mozgást észleltem" (mezo-r36n9.547)
    @Environment(MovementStore.self) private var mozgas: MovementStore?
    @Environment(SportStore.self) private var sportStore: SportStore?
    @Environment(\.workoutFolder) private var workoutFolder
    @State private var movementOpen: DetectedMovement?
    @State private var dismissedMovement: DetectedMovement?
    @State private var movementToast: String?
    @AppStorage(MovementNotifier.switchKey) private var noticeMovement = true

    /// A past day picked on any page; nil = the live day.
    private var pastDay: Date? { chrome?.day }
    private var waiting: Bool { brief == nil && (ReviewSwitch.holdLoading || morning?.loading ?? false || (pastDay != nil && !pastFailed)) }
    private var brief: Brief? { ReviewSwitch.holdLoading ? nil : pastDay == nil ? morning?.brief : pastBrief }
    /// The day could not be read: unknown is not none, so the doors keep their names and carry no value.
    private var unread: Bool { brief == nil && !waiting }

    var body: some View { ScrollViewReader { page($0) } }

    private func page(_ scroll: ScrollViewProxy) -> some View {
        PCPage(tab: .ma, lean: lean, shelfAfter: 14) {   // the shelf waits for the lead's first line: the sky is behind the header
            PCHeader(isToday: pastDay == nil, day: pastDay, onCalendar: { calendarOpen = true }, onSettings: openAccount,
                     onToday: { pick(nil) })
        } content: {
            // one lead in every state, the landscape behind it
            VStack(alignment: .leading, spacing: PC.groupGap) {
                if let brief {
                    atlasNote(brief, scroll)
                } else if message != nil, waiting || problemNote != nil {
                    // his message does not need the brief: it leads while the brief is on its way or cannot be reached
                    atlasNote(nil, scroll)
                } else if waiting {
                    PMaSkeleton().transition(.opacity)
                } else if let note = problemNote {
                    // no brief, no sentence: what is wrong and what to do is the page's lead
                    problemLead(note)
                } else if pastDay == nil {
                    emptyTile(Self.previewLearning ?? napEmptyState(link))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .pcLandscape(.dusk)
            .id(Self.leadAnchor)
            if pastDay == nil, noticeMovement, let movement = mozgas?.movement {
                PMaMozgasCard(movement: movement, waiting: mozgas?.waiting ?? [], onAnswer: { movementOpen = movement },
                              onDismiss: dismissMovement)
                    .id(movement.id)
                    .background { PMaMozgasSeen(waiting: mozgas?.waiting ?? []) }
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            }
            readings
            if brief != nil || waiting || message != nil { section(.problem) }
            if pastDay == nil, let first = firstSteps, !first.finished { PMaFirstSteps(state: first, onOpen: openFirstStep) }
            section(.tanulas)
            doors
            // today's reminders, only when something rings today (mezo-r36n9.421.78)
            section(.emlekeztetok)
            section(.rutinScene)
            section(.rutinCard)
            section(.szakertok)
            section(.timeline)
        }
        .task(id: vitals != nil) { await vitals?.load() }
        .task { await loadFood() }
        .task(id: chrome?.day) { await loadPast() }
        // the picked past day changed: again, without blanking it
        .onDayChange(pastDay.map(maDayString), ignoring: [.sets, .money]) { await loadPast(keeping: true) }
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
            if let szokasok { SzokasokDoor.room(store: szokasok, onOpenLog: { onRoom($0.room) }) }
        }
        .task(id: rutin != nil) {
            rutin?.reload(); await evadStore?.load()
            #if DEBUG
            // stills: `-pMaOpen rutin` opens the Rutin page (row 27)
            if UserDefaults.standard.string(forKey: "pMaOpen") == "uzenet" { try? await Task.sleep(for: .seconds(1.5)); messageOpen = true }
            if UserDefaults.standard.string(forKey: "pMaOpen") == "rutin", rutin != nil { try? await Task.sleep(for: .seconds(1.2)); rutinPage = true }
            // `-pMaOpen szokasok` opens the Szokások page (row 29b's stills, with `-pSzOpen wizard|edit|javasol`)
            if UserDefaults.standard.string(forKey: "pMaOpen") == "szokasok" {
                for _ in 0..<20 where szokasok == nil { try? await Task.sleep(for: .milliseconds(300)) }
                try? await Task.sleep(for: .seconds(1.2)); if szokasok != nil { szokasokRoom = true }
            }
            #endif
        }
        // the first days (mezo-r36n9.421.18): a done step stays ticked; the goal chosen without a weigh-in is applied
        // once, after the first one
        .onChange(of: firstSteps?.done) { _, done in if let done, let m = firstRunMemory { m.firstStepsDone.formUnion(done) } }
        .task(id: suly?.snapshot?.logs.isEmpty == false) { await applyFirstRunPlan() }
        .fullScreenCover(item: $rutinLaunch) { l in if let rutin { RutinWizardCover(launch: l, hub: rutin) } }
        .navigationDestination(isPresented: $rutinPage) { if let rutin { RutinDoor.page(hub: rutin).vkZoomPage(rutinZoom).vkPage() } }
        .animation(reduceMotion ? nil : PCMotion.component, value: testadatok?.card)
        // a day change is never animated over the whole page: it would morph every text while the week's seat slides
        .onChange(of: scenePhase) { _, p in
            // the next look starts with the newest message; with nothing newer he finds his place
            if p == .background, reading != nil, lead(brief).newerWaits { reading = nil }
            guard p == .active else { return }
            Task {
                await vitals?.load(); await loadFood(); await testadatok?.loadCard(); await aHeted?.load(); await szakertok?.load()
                if SzokasokFeature.enabled { await szokasok?.refresh() }
                if let dayReviews { await dayReviews.load(dayReviews.yesterday, force: true) }
            }
        }
        .connectCover(link, isPresented: $connecting)
        .onDayChange(ritmus?.today, only: [.meal]) { await loadFood() }
        // yesterday's words were written again, or something was logged for it late (`mezo-r36n9.585`)
        .onDayChange(dayReviews?.yesterday, ignoring: [.sets, .money]) {
            if let dayReviews { await dayReviews.load(dayReviews.yesterday, force: true) }
        }
        .sheet(isPresented: $messageOpen) {
            if let dayMessages {
                PMaUzenetSheet(store: dayMessages, opened: messageDay,
                               briefs: [brief, morning?.brief].compactMap { $0 }.map(Self.briefMessage), reviews: dayReviews,
                               today: evadToday(BoopClock.now(), calendar: .current),
                               onChat: { q in messageOpen = false; onDiscuss(q) })
                    .pcNarrow()
                    .vkSheetStyle([.large])   // a text to read: it opens whole, also on the smallest phone
            }
        }
        .onChange(of: messageDay) { reading = nil }
        .task(id: MessageKey(day: messageDay, active: scenePhase == .active, ready: dayMessages != nil)) { await loadMessages() }
        // a message written again since (`TEXT` of the day): shown with the next look, not at the next minute
        .onDayChange(messageDay, only: [.texts]) { await dayMessages?.load(messageDay, force: true) }
        .task(id: dayReviews?.yesterday) { if let dayReviews { await dayReviews.load(dayReviews.yesterday) } }
        .task(id: movementKey) { await lookForMovement() }
        #if DEBUG
        .task(id: mozgas?.movement != nil) {
            // stills: `-pMaOpen mozgas` opens its sheet
            if UserDefaults.standard.string(forKey: "pMaOpen") == "mozgas", let m = mozgas?.movement {
                try? await Task.sleep(for: .seconds(0.6)); movementOpen = m
            }
        }
        #endif
        .sheet(item: $movementOpen) { m in
            SportLogSheet(detected: m) { payload in
                sportStore?.noteLogged(payload)
                movementOpen = nil
                dismissedMovement = nil
                withAnimation(reduceMotion ? nil : PCMotion.component) { mozgas?.close(m) }
                movementToast = "Elmentve, \(sportArticle(SportKind(wire: payload.sport).inSentence)) bekerült a napodba"
            }
            .pcSheetStyle([.large])
        }
        .vkToast($movementToast, action: dismissedMovement == nil ? nil : "Visszavonom") {
            if let back = dismissedMovement { withAnimation(reduceMotion ? nil : PCMotion.component) { mozgas?.reopen(back) } }
            dismissedMovement = nil
        }
        .sheet(isPresented: $calendarOpen) {
            PCCalendarSheet(selected: pastDay ?? Date(), hue: .recovery, latest: Date()) { picked in
                calendarOpen = false
                pick(picked)
            }
            .pcSheetStyle()
        }
        #if DEBUG
        .task { if UserDefaults.standard.bool(forKey: "maCalendar") { calendarOpen = true } }
        .task(id: szokasok?.snapshot != nil) {
            if UserDefaults.standard.bool(forKey: "previewSzokasok"), szokasok?.snapshot != nil { szokasokRoom = true }
        }
        #endif
    }

    // MARK: - Data

    /// Today's meals, read only for the first days' card (its „first meal" step); nothing else on Ma shows food.
    private func loadFood() async {
        guard let food, let first = firstSteps, !first.finished else { return }
        kaja = try? await food.kajaDay(on: Date(), week: false)
    }

    private func pick(_ day: Date?) { chrome?.pick(day) }

    /// A past day's brief: fetched into the page, never into the store.
    private func loadPast(keeping: Bool = false) async {
        if !keeping { pastBrief = nil }
        pastFailed = false
        guard let day = pastDay, let morning else { return }
        let ymd = maDayString(day)
        do {
            let b = try await morning.brief(for: ymd)
            if pastDay.map(maDayString) == ymd { pastBrief = b }
        } catch {
            if !Task.isCancelled, pastDay.map(maDayString) == ymd { pastFailed = pastBrief == nil }
        }
        // the day's review stands on its own: a brief that cannot be read does not hide it
        await dayReviews?.load(ymd, force: keeping)
    }

    /// The ground follows the day: cooler when recovered, warmer when the load runs ahead of it.
    private var lean: PCLean {
        let rings = dailyScores(brief)
        guard let rec = rings.first(where: { $0.kind == .regeneracio })?.percent else { return .balanced }
        let load = rings.first(where: { $0.kind == .terheles })?.percent ?? 50
        return .live(0.5 + Double(min(load, 120) - rec) / 180)
    }

    /// What makes a new look at the movements worth it: the day's brief, a finished sync, a return to the app, the switch,
    /// a sport or workout logged anywhere.
    private struct MovementKey: Equatable {
        var on: Bool, active: Bool, syncing: Bool, day: String?, resting: Bool, pulses: [Int?]?, logged: Int, workouts: Int
    }
    private var movementKey: MovementKey {
        let day = morning?.brief?.day
        var syncing = false
        if case .running? = link?.sync.phase { syncing = true }
        return MovementKey(on: noticeMovement, active: scenePhase == .active, syncing: syncing, day: morning?.brief?.date,
                           resting: day?.recovery != nil, pulses: day?.restingHrWeek,
                           logged: ritmus?.days.waiting([.movement]) ?? 0,
                           workouts: ritmus?.days.stamp(anyDay: [.movement]) ?? 0)
    }

    /// Reads Health for a movement to ask about; never while kímélő mód is on, the switch is off or a sync is running.
    private func lookForMovement() async {
        guard let mozgas else { return }
        let key = movementKey
        guard key.active, !key.syncing else { return }
        guard key.on, let day = morning?.brief?.day else { await mozgas.refresh(nil); return }
        await testadatok?.loadProfile()
        let queue = await ritmus?.outbox.queue ?? []
        let body = MovementDetector.Body(birthDate: testadatok?.profile?.birthDate, pulses: day.restingHrWeek, on: BoopClock.now(),
                                         calendar: Calendar(identifier: .gregorian))
        let user = BackgroundSyncHost.lastUserId
        // what the background check goes by until the app is opened again (`mezo-r36n9.587`)
        if let user { MovementBasis(body: body, resting: day.recovery != nil, savedAt: BoopClock.now()).save(user) }
        guard day.recovery == nil else { await mozgas.refresh(nil); return }
        let context = MovementStore.Context(body: body, busy: MovementStore.Context.queued(queue) + EdzesStore.workoutSpans(in: workoutFolder))
        #if DEBUG
        // `-mozgasSzamlalo YES`: how often it would have asked in two weeks, counts only, on the console
        if UserDefaults.standard.bool(forKey: "mozgasSzamlalo") { print("MOZGAS", (try? await mozgas.calibration(context)) ?? "failed") }
        #endif
        // nothing waits any more: what the phone said is done (a card in front of him says so itself, `PMaMozgasSeen`)
        if await mozgas.refresh(context), mozgas.waiting.isEmpty, let user { MovementNotifier(userId: user).seen([]) }
    }

    /// „Nem edzés volt": the card leaves at once, the toast brings it back for a few seconds.
    private func dismissMovement() {
        guard let movement = mozgas?.movement else { return }
        dismissedMovement = movement
        withAnimation(reduceMotion ? nil : PCMotion.component) { mozgas?.close(movement) }
        movementToast = "Rendben, erre nem kérdezek rá újra"
    }

    // MARK: - The three readings

    /// Terhelés · Regeneráció · Alvás: three bare rings side by side, rows under each other at the largest sizes.
    private var readings: some View {
        let rings = dailyScores(brief)
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        let row = layout {
            ForEach(ScoreKind.allCases) { kind in
                if let ring = rings.first(where: { $0.kind == kind }) { scoreTile(ring) }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 8)
        // the three rings stand in the landscape without a card (owner, 2026-12-31), pressed-in on a past day, where they
        // open nothing; without the landscape („Reduce Transparency") they are on a card
        return Group {
            if pastDay == nil, !solid {
                // at the largest sizes the rows reach 14 points into the page's margin: the zoom source clips each row to
                // its own frame, and the ring's light needs that room (its ring still starts on the text's line)
                row.pcNarrow().padding(.horizontal, typeSize.isAccessibilitySize ? -Self.bigRowRoom : 0)
            } else if pastDay == nil { PCTile(padding: 0) { row } } else { PCWell(padding: 0, radius: PC.tileRadius) { row } }
        }
    }

    /// The side room of a reading's row at the largest text sizes.
    private static let bigRowRoom: CGFloat = 14

    private func scoreTile(_ ring: ScoreRing) -> some View {
        let big = typeSize.isAccessibilitySize
        // the three rings are the same size, with or without a target band outside them
        let size: CGFloat = (big ? 84 : 62) + (ring.pcBand == nil ? 0 : 2 * PCDial.bandRoom)
        let dial = PCDial(value: ring.percent.map(Double.init), hue: ring.pcHue, band: ring.pcBand, size: size,
                          valueText: ring.percent.map { "\($0)" }, over: ring.over, accessibilityName: ring.kind.title)
            .padding(ring.pcBand == nil ? PCDial.bandRoom : 0)
        let name = Text(ring.kind.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
        return scoreButton(ring) {
            Group {
                if big {
                    // one row for all three; the name stops growing at accessibility2 so the longest one fits the SE
                    HStack(spacing: 14) {
                        dial
                        name.lineLimit(1).minimumScaleFactor(0.8).dynamicTypeSize(...DynamicTypeSize.accessibility2)
                        Spacer(minLength: 0)
                    }
                } else {
                    VStack(spacing: 0) { dial; name.lineLimit(1).minimumScaleFactor(0.7) }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.vertical, 10).padding(.horizontal, big ? Self.bigRowRoom : 2)
        }
    }

    /// A reading is raised (it opens its page) on the live day, and pressed-in (only to read) on a past day.
    @ViewBuilder private func scoreButton<L: View>(_ ring: ScoreRing, @ViewBuilder label: () -> L) -> some View {
        if pastDay != nil {
            label()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(ring.accessibility)
        } else {
            Button { onScore(ring.kind) } label: {
                label().contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
            }
            .buttonStyle(PCPress())
            .vkZoomSource(ShellPage.score(ring.kind), radius: PC.tileRadius)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(waiting ? "\(ring.kind.title), töltöm" : ring.accessibility)
            .accessibilityHint("Megnyitja a \(ring.kind.title) részleteit")
            .accessibilityAddTraits(.isButton)
        }
    }

    // MARK: - Sections (the shipping order and visibility rule)

    private var rutinState: RutinCardState? {
        guard pastDay == nil, let rutin else { return nil }
        return RutinCardState.of(season: evadStore?.overview?.season, week: evadStore?.overview?.head.week,
                                 saved: rutin.saved, today: RutinHub.today())
    }

    /// The shipping rule of what is there today; the order on the page is this variant's own.
    private var sections: [MaSection] {
        maSections(isToday: pastDay == nil, hasBrief: brief != nil, hasTanulasCard: testadatok?.card != nil || aHeted?.cardOpen == true,
                   rutin: rutinState, hasProblem: problemNote != nil,
                   hasSzakertok: szakertok?.rowAvailable ?? false,
                   hasSzokasok: SzokasokFeature.enabled && szokasok?.snapshot != nil,
                   hasReminders: PMaEmlekeztetokCard.visible(now: BoopClock.now()))
    }

    @ViewBuilder private func section(_ s: MaSection) -> some View {
        if sections.contains(s) { content(s) }
    }

    @ViewBuilder private func content(_ s: MaSection) -> some View {
        switch s {
        case .rutinCard:
            if let state = rutinState {
                PMaRutinCard(state: state, overview: evadStore?.overview) {
                    switch state {
                    case .planned, .active: rutinZoom = "rutin-card"; rutinPage = true
                    default: rutinLaunch = rutin?.startLaunch()
                    }
                }
                .vkZoomSource("rutin-card", radius: PC.tileRadius)
            }
        case .problem:
            if let note = problemNote { problemBanner(note) }
        case .szakertok:
            if let szakertok { PMaSzakertokRow(store: szakertok) }
        case .emlekeztetok:
            // today's reminders with their ticks; the card opens the Emlékeztetők page (`mezo-r36n9.421.78`)
            PMaEmlekeztetokCard(now: BoopClock.now()) { RitmusRouter.shared.openReminders() }
        case .tanulas:
            if let aHeted, aHeted.cardOpen {
                PMaHetedCard(store: aHeted, onOpen: onHeted).vkZoomSource(ShellPage.aHeted, radius: PC.tileRadius)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            } else if let card = testadatok?.card {
                PMaTanulasCard(card: card, onOpen: onHeti, onDismiss: { Task { await testadatok?.dismissCard() } })
                    .vkZoomSource(ShellPage.testadatok(.het), radius: PC.tileRadius)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            }
        case .rutinScene:
            if let o = evadStore?.overview {
                PMaRutinScene(overview: o) { rutinZoom = "rutin-scene"; rutinPage = true }.vkZoomSource("rutin-scene", radius: PC.tileRadius)
            }
        case .timeline:
            // the whole day stays on the page, in clock order (owner, 2026-12-27)
            if let brief {
                VStack(alignment: .leading, spacing: PC.gap) {
                    PCGroupHead("A nap menete")
                    PMaTimeline(entries: dayTimeline(brief), brief: brief)
                }
            }
        // the hero and the grid place these themselves
        case .boop, .napCarousel, .szokasok:
            EmptyView()
        }
    }

    // MARK: - Atlas's verdict

    private static let leadAnchor = "ma-lead"

    private func lead(_ brief: Brief?) -> MaLead {
        maLead(message: message, brief: brief.map(Self.briefMessage), reading: reading,
               hasReview: pastDay != nil && dayReviews?.review(for: messageDay) != nil, day: messageDay)
    }

    private func atlasNote(_ brief: Brief?, _ scroll: ScrollViewProxy) -> some View {
        // the day's latest message leads; until the first one the brief's own sentence does
        // a finished day is told by its review
        let lead = lead(brief)
        let review = lead.review ? dayReviews?.review(for: messageDay) : nil
        let message = lead.message, text = lead.text
        let head = review != nil ? "Így telt a napod" : message?.title ?? brief.map { maiCopy($0, .forma).headline } ?? ""
        let whose = pastDay.map { "Atlas aznapi üzenete, \(Self.dayWord($0))" } ?? "Atlas mai üzenete"
        // the day's marks say more than the text's first sentence („Jó nap volt.")
        let marks = review.map { $0.chips.isEmpty ? $0.preview : $0.chips.map(\.label).joined(separator: " · ") }
        let sentence = marks ?? message.map { $0.lead ?? "" } ?? brief.map { maiCopy($0, .forma).sentence } ?? ""
        let isNew = !lead.open && pastDay == nil && message.map { dayMessages?.isNew($0) ?? false } ?? false
        return PMaAtlasCard(part: review != nil ? .evening : message?.part ?? .morning, headline: head, sentence: sentence,
                            // the time belongs to the brief's own sentence; a message says its part of the day instead
                            spoken: "\(whose)\(isNew ? ", új" : ""). \((review == nil ? message : nil).map { $0.part.word + ". " } ?? "")\(head). \(text == nil ? sentence : maLeadSentence(sentence, body: text?.body ?? []) ?? "")\(message == nil && review == nil ? brief.map { " " + maClock($0.generatedAt) } ?? "" : "")",
                            isNew: isNew, textId: text?.id, text: text?.body ?? [], open: lead.open, onlySheet: review != nil,
                            onToggle: {
                                withAnimation(reduceMotion ? nil : PCMotion.component) { reading = lead.open ? nil : text }
                                if !lead.open { markRead(text) }
                            },
                            onRead: { markRead(text) },
                            onClosedBelow: { withAnimation(reduceMotion ? nil : PCMotion.component) { scroll.scrollTo(Self.leadAnchor, anchor: .top) } },
                            others: hasOthers, newerWaits: lead.newerWaits,
                            onDiscuss: { onDiscuss(PMaUzenetSheet.question(text, today: evadToday(BoopClock.now(), calendar: .current))) },
                            onSheet: { messageOpen = true })
    }

    /// Today's newest message was read on the card: it stops being new.
    private func markRead(_ text: DayMessage?) {
        guard pastDay == nil, let dayMessages, let message, message.id == text?.id else { return }
        Task { await dayMessages.markRead(message) }
    }

    /// Another message of the day, or an earlier day with something to read.
    private var hasOthers: Bool {
        guard let dayMessages else { return false }
        let reviewed = dayReviews.flatMap { r in r.review(for: r.yesterday) == nil ? nil : r.yesterday }
        return dayMessages.messages.messages(on: messageDay).count > 1
            || dayMessages.messages.day(before: messageDay, also: Set([reviewed].compactMap { $0 })) != nil
    }

    private static func dayWord(_ d: Date) -> String {
        d.formatted(.dateTime.month(.abbreviated).day().locale(Locale(identifier: "hu_HU")))
    }

    /// The brief in its own words, for a day (or the hours before the morning message) without one.
    private static func briefMessage(_ b: Brief) -> DayMessage {
        DayMessage(date: b.date, part: .morning, title: maiCopy(b, .forma).headline, lead: maiCopy(b, .forma).sentence,
                   body: b.brief.map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty })
    }

    /// The day the page shows, for its messages (`mezo-r36n9.574`).
    /// Yesterday's brief can still be on the screen after midnight; its messages are not today's.
    private var messageDay: String { pastDay.map(maDayString) ?? evadToday(BoopClock.now(), calendar: .current) }
    private var message: DayMessage? { dayMessages?.messages.lead(on: messageDay) }

    private struct MessageKey: Equatable { let day: String, active: Bool, ready: Bool }

    /// The day's messages now, and for a while again: the morning one is written a minute after the night arrives, which
    /// is often the very opening of the app.
    private func loadMessages() async {
        guard let dayMessages, scenePhase == .active else { return }
        await dayMessages.load(messageDay)
        guard pastDay == nil else { return }
        for _ in 0..<10 {
            try? await Task.sleep(for: .seconds(60))
            guard !Task.isCancelled else { return }
            await dayMessages.load(messageDay)
        }
    }

    // MARK: - The day's doors: Egészség, Szokások

    private enum Door { case egeszseg, szokasok }

    /// Egészség and Szokások, one roomy card each. Étel and Mozgás have their own tabs and are not repeated here
    /// (owner, 2026-12-27); what was eaten and trained today is in the day's timeline below.
    @ViewBuilder private var doors: some View {
        // today's habits only: a past day never shows them, not even one that failed to load
        let habits = pastDay == nil && (sections.contains(.szokasok) || (unread && SzokasokFeature.enabled)) ? szokasok : nil
        let list: [Door] = (pastDay == nil && (brief != nil || unread) ? [.egeszseg] : []) + (habits == nil ? [] : [.szokasok])
        if !list.isEmpty {
            VStack(spacing: PC.groupGap) {
                ForEach(list, id: \.self) { door($0) }
                if let habits { PMaLancaidLine(store: habits) }
            }
        }
    }

    @ViewBuilder private func door(_ d: Door) -> some View {
        switch d {
        case .egeszseg:
            if unread {
                PMaBareTile(icon: "pc-ico-heart", fallback: "heart.fill", hue: .recovery, name: "Egészség",
                            hint: "Megnyitja a Test oldalt", onOpen: { onTab(.test) })
            } else {
                PMaEgeszsegTile(vitals: vitals, suly: suly, brief: morning?.brief, onOpen: { onTab(.test) })
            }
        case .szokasok:
            if let szokasok {
                // habits that are really there stay tickable; an empty or unknown list invites nothing on an unread day
                if unread, !szokasok.chains.contains(where: { $0.isActive && !$0.habits.isEmpty }) {
                    PMaBareTile(icon: "pc-ico-clipboard", fallback: "checklist", hue: .action, name: "Szokások",
                                hint: "Megnyitja a Szokások szobát", onOpen: { szokasokRoom = true })
                } else {
                    PMaSzokasokTile(store: szokasok, onOpenRoom: { szokasokRoom = true },
                                    onOpenWizard: { szokasWizard = SzWizardLaunch.new(szokasok) },
                                    onOpenLog: { onRoom($0.room) })
                }
            }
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

    private func retry() {
        if pastDay != nil { Task { await loadPast() } } else { Task { await morning?.load(date: Date()) } }
    }

    private func problemBanner(_ note: String) -> some View {
        let big = typeSize.isAccessibilitySize
        let layout = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            Image(systemName: "wifi.exclamationmark").font(.subheadline.weight(.semibold)).foregroundStyle(PC.warmDeep).accessibilityHidden(true)
            Text(note).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: big ? .infinity : nil, alignment: .leading)
            if !big { Spacer(minLength: 8) }
            Button("Újra", action: retry).buttonStyle(PCPlain())
                .font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(PC.actionText)
                .frame(minWidth: 44, minHeight: 44)
        }
        // whole words only: past accessibility3 the longest word no longer fits the SE
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 16).padding(.trailing, big ? 16 : 8).padding(.vertical, big ? 12 : 4)
        .background(RoundedRectangle(cornerRadius: PC.wellRadius, style: .continuous).fill(PC.warmSoft))
    }

    /// The lead of a day that could not be read: in Atlas's place, one sentence and the retry.
    private func problemLead(_ note: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: "wifi.exclamationmark").font(.system(size: 30, weight: .semibold))
                .foregroundStyle(PC.warmDeep).accessibilityHidden(true)
            Text(note).font(PCFont.display(24, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                .fixedSize(horizontal: false, vertical: true)
            PCPrimaryButton("Újra", compact: true, action: retry)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(PC.tilePadding)
        .pcCard { PCRaised(tint: .load) }
    }

    /// This person's first-run memory on this device (`Porcelan/Indulas/IndulasMemory.swift`).
    private var firstRunMemory: IndulasMemory? { link.map { IndulasMemory(userId: $0.userId) } }

    /// The first days' steps (`Porcelan/Indulas/PElsoLepesek.swift`, mezo-r36n9.421.18), from what the page already
    /// reads: today's meals, today's check-ins and close in the day ledger, the weigh-ins.
    private var firstSteps: ElsoLepesek? {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "previewFirstSteps") { return .sample }
        #endif
        guard let m = firstRunMemory else { return nil }
        let today = ritmus?.ledger.ledger(for: localDay(.now))
        return ElsoLepesek.of(finishedAt: m.finishedAt, now: .now, calendar: .current, skippedWeight: m.skippedWeight,
                              hasWeight: suly?.snapshot?.logs.isEmpty == false, hasMeal: kaja?.meals.isEmpty == false,
                              hasCheckIn: today?.checkIns.isEmpty == false, hasClose: today?.close != nil,
                              remembered: m.firstStepsDone)
    }

    /// Each step opens the door the app already has.
    private func openFirstStep(_ step: ElsoLepesek.Step) {
        switch step {
        case .merleg: onRoom(RoomEntry(.suly))
        case .etkezes: onEtel()
        case .checkin: RitmusRouter.shared.open(.checkin)
        case .zaras: RitmusRouter.shared.open(.este)
        }
    }

    /// The goal chosen in the first run without a weigh-in, applied the way the short setup applies one.
    private func applyFirstRunPlan() async {
        guard let m = firstRunMemory, let testadatok else { return }
        _ = await applyWaitingPlan(memory: m, hasWeight: suly?.snapshot?.logs.isEmpty == false) { plan in
            let change = indulasGoalChange(plan)
            do throws(TDGoalError) { try await testadatok.applyGoal(change) }
            catch .stale { try await testadatok.applyGoal(change) }   // the season moved meanwhile: once more on the fresh one
        }
    }
    private static var previewLearning: NapEmptyState? {
        #if DEBUG
        let n = UserDefaults.standard.integer(forKey: "previewNights")
        return n > 0 ? .learning(nights: n) : nil
        #else
        nil
        #endif
    }

    private func emptyTile(_ state: NapEmptyState) -> some View {
        let copy = napCopy(state)
        return VStack(alignment: .leading, spacing: 12) {
            Text(copy.title).font(PCFont.group).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
            if case .learning(let nights) = state { PMaTanulas(nights: nights) }
            else { Text(copy.sentence).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true) }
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
        .pcCard { PCPressed(radius: PC.tileRadius) }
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
}

// MARK: - Skeleton

/// The first brief is on its way: quiet bones in the shape of what comes, never a made-up number.
struct PMaSkeleton: View {
    @Environment(\.accessibilityReduceTransparency) private var solid

    var body: some View {
        // the lead's own shape in the landscape (chip, headline, sentence, button), so nothing jumps when it arrives
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) { PCBone(width: 34, height: 34, radius: 17); PCBone(width: 104, height: 12) }
                PCBone(width: 190, height: 24)
            }
            .frame(height: 184)
            VStack(alignment: .leading, spacing: 10) { PCBone(height: 12); PCBone(width: 180, height: 12) }
            PCBone(height: 52, radius: 14).padding(.top, 20)
        }
        .padding(PC.tilePadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .pcCard { if solid { PCRaised() } else { Color.clear } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A nap betöltése folyamatban")
    }
}
