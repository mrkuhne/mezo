import SwiftUI
import BoopCore
import BoopDesign

// The Tengerszem face of Ma (design experiment `mezo-r36n9.432`, round 2). `MaPage` keeps its state, loaders, sheets,
// covers and destinations; this only draws them. Top to bottom, on the sage lake photograph:
//  · the day's verdict in bold sans straight on the photo, then the „Mai állapot" progress panel: Regeneráció as the
//    big number, Terhelés and Alvás as nested glass tiles (each opens its score page)
//  · „Atlas üzenete" panel (serif note, time + sun illustration, „Beszéljük meg") and „Atlas a tegnapról" as a photo card
//  · „A mai napod" panel (three rows on inner glass) and the „Idővonal" panel; the existing weekly / Szokások / Rutin /
//    Szakértők components follow in the host's own section order (`maSections`)
// The rows and the timeline live in `TSMaDay.swift`.

extension MaPage {
    var tsFace: some View {
        let day = TSDay.shared
        let list = sections
        return ScrollViewReader { proxy in
            TSPage(weather: .ma, title: TSTab.ma.title, compactDate: day.compact, onCompactDate: { calendarOpen = true },
                   hour: day.plateHour, refresh: nil) {
                TSMainHeader(tab: .ma, marks: [:], markHint: nil, onCalendar: { calendarOpen = true })
            } content: {
                VStack(alignment: .leading, spacing: TS.gapL) {
                    tsGlance.tsMaEnter(0).id("top")
                    if waiting { tsSkeleton.transition(.opacity) }
                    ForEach(Array(list.enumerated()), id: \.element) { i, s in
                        tsSection(s, after: i > 0 ? list[i - 1] : nil).tsMaEnter(i + 1)
                    }
                    if brief == nil, !waiting, pastDay == nil, problemNote == nil {
                        tsEmpty(napEmptyState(link)).tsMaEnter(list.count + 1)
                    }
                }
                .padding(.horizontal, TS.margin)
                .padding(.top, TS.gap)
            }
            #if DEBUG
            // Simulator review: `-maScroll top|scene|mid|bottom|heted|szokasok|rutin|szakertok`.
            .task {
                guard let to = UserDefaults.standard.string(forKey: "maScroll") else { return }
                try? await Task.sleep(for: .milliseconds(900))
                proxy.scrollTo(to, anchor: .top)
            }
            // the demo tour (`-tsTour 1`, TSShell) scrolls Ma for real, so the header and the bar react as to a finger
            .onReceive(NotificationCenter.default.publisher(for: .tsTourScroll)) { n in
                guard let to = n.object as? String else { return }
                withAnimation(.smooth(duration: 1.4)) { proxy.scrollTo(to, anchor: .top) }
            }
            #endif
        }
        // the shared day: the header writes it, Ma follows with its own `pick` (the calendar sheet already picked)
        .onChange(of: TSDay.shared.day, initial: true) { _, d in
            if d.map(maDayString) != pastDay.map(maDayString) { pick(d) }
        }
    }

    // MARK: glance

    private var tsGlance: some View {
        TSMaGlance(rings: dailyScores(brief), waiting: waiting, past: pastDay != nil, onScore: onScore)
    }

    // MARK: sections, in the host's order

    @ViewBuilder private func tsSection(_ s: MaSection, after prev: MaSection?) -> some View {
        switch s {
        case .problem:
            if let note = problemNote {
                TSProblem(note) {
                    // the host's own retry: that day again, or today's brief
                    if let day = pastDay { pick(day) } else { Task { await morning?.load(date: Date()) } }
                }
            }
        case .boop:
            if let brief { tsMessage(brief).id("scene") }
        case .napCarousel:
            if let brief {
                TSMaDayRows(brief: brief, kajaPoints: pastDay == nil ? kaja?.score : nil, today: pastDay == nil,
                            vitals: pastDay == nil ? vitals : nil, onKaja: { onRoom(RoomEntry(.fuel)) },
                            onSport: { onTab(.edzes) }, onHealth: { onTab(.test) })
                    .id("mid")
            }
        case .timeline:
            if let brief {
                TSMaTimeline(entries: dayTimeline(brief),
                             sleepScore: dailyScores(brief).first { $0.kind == .alvas }?.percent.map { min($0, 100) })
                    .id("bottom")
            }
        // the host's cards, as doors (owner round 2: less on the card, the detail one tap away)
        case .tanulas: TSTanulasDoor(onHeti: onHeti, onHeted: onHeted).id("heted")
        case .szokasok: TSSzokasokDoor(onRoom: onRoom).id("szokasok")
        case .rutinCard, .rutinScene: TSRutinDoor().id("rutin")
        case .szakertok: TSSzakertokDoor().id("szakertok")
        }
    }

    /// Atlas's message: the brief's topics on the card, the text in the sheet it opens, and yesterday's review as a photo card.
    private func tsMessage(_ brief: Brief) -> some View {
        let text = brief.brief.map(\.text).joined(separator: " ")
        let clock = maClock(brief.generatedAt)
        let review = yesterdayReview
        return TSMaMessage(text: text.isEmpty ? "Még gyűjtöm a mai képet." : text,
                           time: pastDay == nil ? "ma \(clock)" : clock,
                           topics: tsTopics(brief.brief.map(\.link)),
                           hasYesterday: review != nil,
                           onChat: onChat,
                           onYesterday: { yesterdayOpen = yesterdayReview })
    }

    /// The distinct topics of the lines, in the order they first appear.
    private func tsTopics(_ links: [Brief.Link?]) -> [Brief.Link] {
        var out: [Brief.Link] = []
        for case let l? in links where !out.contains(l) { out.append(l) }
        return out
    }

    // MARK: states

    /// The first brief is on its way: bones for the message and the three rows (the glance shows its own).
    private var tsSkeleton: some View {
        TSSkeleton("A nap") {
            VStack(alignment: .leading, spacing: TS.gapL) {
                VStack(alignment: .leading, spacing: 10) {
                    TSBone(140, height: 20)
                    TSBone(); TSBone(); TSBone(220)
                    TSBone(150, height: 44, radius: 16)
                }
                VStack(alignment: .leading, spacing: 18) {
                    TSBone(130, height: 20)
                    ForEach(0..<3, id: \.self) { _ in
                        HStack(spacing: 14) {
                            TSBone(50, height: 50, radius: 25)
                            VStack(alignment: .leading, spacing: 8) { TSBone(150); TSBone(210, height: 11) }
                        }
                    }
                }
            }
        }
    }

    /// No brief yet (not connected, first sync, learning, no calendar): the Nap page's words and its one action.
    private func tsEmpty(_ state: NapEmptyState) -> some View {
        let copy = napCopy(state)
        let act: (() -> Void)?
        switch state {
        case .notConnected: act = { connecting = true }
        case .offline, .syncFailed: act = { Task { await link?.syncNow() } }
        default: act = nil
        }
        return TSEmpty(copy.title, line: copy.sentence, actionTitle: act == nil ? nil : copy.action, action: act)
    }
}

// MARK: - The glance

/// The „Mai állapot" panel: three gauges — Regeneráció large, Terhelés and Alvás smaller beside it (under it at the
/// accessibility text sizes). The name under each, nothing else; the number sits inside the ring, Terhelés' target band
/// as a lighter arc. Each opens its score page; a past day only shows. The full sentence is the VoiceOver label.
struct TSMaGlance: View {
    let rings: [ScoreRing]
    let waiting: Bool
    let past: Bool
    let onScore: (ScoreKind) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var lead: ScoreRing? { rings.first { $0.kind == .regeneracio } }
    private var others: [ScoreRing] { rings.filter { $0.kind != .regeneracio } }

    var body: some View {
        TSPanel {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 16) {
                    if let lead { gauge(lead, size: 120) }
                    ForEach(others) { gauge($0, size: 84) }
                }
            } else {
                HStack(alignment: .center, spacing: 14) {
                    if let lead { gauge(lead, size: 120) }
                    ForEach(others) { gauge($0, size: 72) }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func tint(_ kind: ScoreKind) -> Color {
        switch kind {
        case .regeneracio: TS.sage
        case .terheles: TS.ochre
        case .alvas: TS.dusk
        }
    }

    private func gauge(_ ring: ScoreRing, size: CGFloat) -> some View {
        let value: Double? = waiting ? nil : ring.percent.map { Double($0) }
        let figure: String = waiting ? "–" : (ring.percent.map { "\($0)" } ?? "–")
        let band: ClosedRange<Double>? = ring.band.map { Double($0.lowerBound)...Double($0.upperBound) }
        return Button { onScore(ring.kind) } label: {
            VStack(spacing: 6) {
                TSGauge(value: value, range: 0...100, band: waiting ? nil : band, tint: tint(ring.kind), size: size,
                        figure: figure, unit: nil)  // the ring is the scale; no "%" (round 4)
                Text(ring.kind.title).font(TSType.small.weight(.semibold)).foregroundStyle(TS.ink2)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(minWidth: TS.touch, minHeight: TS.touch)
            .contentShape(Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(waiting ? "\(ring.kind.title), töltöm" : ring.accessibility)
        }
        .buttonStyle(TSPressStyle())
        .vkZoomSource(ShellPage.score(ring.kind), radius: TS.rInner)
        .disabled(past)
        .accessibilityHint(hint(ring))
    }

    private func hint(_ ring: ScoreRing) -> String {
        past ? "A részletek a mai napnál nyílnak meg"
             : "Megnyitja \(ring.kind == .alvas ? "az" : "a") \(ring.kind.title) részleteit"
    }
}

// MARK: - Atlas's message

/// „Atlas üzenete": the painted sun and one small mark per topic of the message (moon = sleep, heart = pulse, sun =
/// the day) — no text on the card. The whole card opens a sheet with the words, the time and the way into the chat.
/// „Atlas a tegnapról" follows as a photo card (no preview line) when yesterday's review exists.
struct TSMaMessage: View {
    let text: String
    let time: String
    let topics: [Brief.Link]
    let hasYesterday: Bool
    let onChat: () -> Void
    let onYesterday: () -> Void
    @State private var open = false

    private func symbol(_ l: Brief.Link) -> String {
        switch l { case .sleep: "moon.fill"; case .heart: "heart.fill"; case .day: "sun.max.fill" }
    }
    private func tint(_ l: Brief.Link) -> Color {
        switch l { case .sleep: TS.dusk; case .heart: TS.rose; case .day: TS.ochre }
    }
    private func word(_ l: Brief.Link) -> String {
        switch l { case .sleep: "alvás"; case .heart: "pulzus"; case .day: "a nap" }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: TS.gap) {
            Button { open = true } label: {
                HStack(spacing: 14) {
                    TSIllustration(.sun, radius: 14).frame(width: 76, height: 76)
                        // the message bubble sticks half out of the picture's top edge
                        .overlay(alignment: .top) {
                            Image(systemName: "ellipsis.bubble.fill")
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white.opacity(0.92), TS.sage)
                                .font(.system(size: 26, weight: .semibold))
                                .padding(7)
                                .background { Color.clear.tsGlass(in: Circle(), .inner) }
                                .shadow(color: TS.sage.opacity(0.35), radius: 6, y: 3)
                                .offset(y: -20)
                                .accessibilityHidden(true)
                        }
                    HStack(spacing: 10) {
                        ForEach(topics, id: \.rawValue) { t in TSMark(symbol(t), tint: tint(t), size: 30) }
                    }
                    Spacer(minLength: 0)
                }
                .padding(10)
                .padding(.top, 12)
                .frame(maxWidth: .infinity, minHeight: TS.touch, alignment: .leading)
                .tsGlass(in: RoundedRectangle(cornerRadius: TS.rInner, style: .continuous), .inner)
                .contentShape(Rectangle())
            }
            .buttonStyle(TSPressStyle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(([ "Atlas üzenete" ] + topics.map(word)).joined(separator: ", "))
            .accessibilityHint("Megnyitja")
            .accessibilityAddTraits(.isButton)
            if hasYesterday {
                TSPhotoCard(image: nil, title: "Tegnap", height: 150, fallback: .naplo, action: onYesterday)
                    .accessibilityLabel("Tegnap, Atlas a tegnapról")
                    .accessibilityHint("Megnyitja Atlas rövid értékelését a tegnapi napról")
            }
        }
        .sheet(isPresented: $open) {
            TSMaMessageSheet(text: text, time: time) {
                open = false
                // let the sheet finish closing before the chat opens over the page
                Task {
                    try? await Task.sleep(for: .milliseconds(350))
                    onChat()
                }
            }
            .presentationDetents([.medium, .large])
            .presentationBackground(TS.ground)
        }
    }
}

/// The sheet behind the Atlas card: the message in full, when it was written, and „Beszéljük meg".
private struct TSMaMessageSheet: View {
    let text: String
    let time: String
    let onChat: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TS.gap) {
                HStack(spacing: 12) {
                    TSIllustration(.sun, radius: 12).frame(width: 44, height: 44)
                    Text("Atlas üzenete").tsPanelTitle()
                    Spacer(minLength: 0)
                    Text(time).font(TSType.numberS).foregroundStyle(TS.ink2)
                }
                TSAtlasNote(text)
                    .accessibilityLabel("Atlas üzenete: \(text)")
                TSButton("Beszéljük meg", kind: .secondary, icon: "bubble.left.and.bubble.right", action: onChat)
                    .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
            }
            .padding(TS.margin)
        }
    }
}

// MARK: - Doors (Heti tanulás · Szokások · Rutin · Szakértők)

/// Heti tanulás / „A heted": one door to the weekly page. The Monday lesson card keeps its „Rendben" (hides the card)
/// as the door's one action; „Megnézem" is the door itself.
/// The Monday lesson card's title — one place; the owner picks the final name.
private let tanulasTitle = "Mennyit égetsz valójában?"  // owner pick, 2026-12-14

private struct TSTanulasDoor: View {
    let onHeti: () -> Void
    let onHeted: () -> Void
    @Environment(AHetedStore.self) private var aHeted: AHetedStore?
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if let aHeted, aHeted.cardOpen {
                TSDoor(.notebook, title: "A heted", onOpen: onHeted)
                    .vkZoomSource(ShellPage.aHeted, radius: TS.rCard)
            } else if let card = testadatok?.card {
                TSDoor(.notebook, title: tanulasTitle,
                       actionTitle: "Rendben", onAction: { Task { await testadatok?.dismissCard() } },
                       trailing: AnyView(stepGauge(card.stepKcal)),
                       spoken: "\(tanulasTitle) Atlas a múlt héten \(abs(card.stepKcal)) kilokalóriával \(card.stepKcal < 0 ? "kevesebbre" : "többre") becsüli a napi égetésed. Megnyitja, hogy megjelöld a teljes napokat.",
                       onOpen: onHeti)
                    .vkZoomSource(ShellPage.testadatok(.het), radius: TS.rCard)
            }
        }
        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
    }

    /// The week's change of the base as one small gauge: „−30 kcal" in dusk, „+30" in ochre. The old → new values and the
    /// date are on the page the door opens.
    private func stepGauge(_ step: Int) -> some View {
        let sign = step > 0 ? "+" : (step < 0 ? "−" : "±")
        return TSGauge(value: Double(abs(step)), range: 0...100, tint: step < 0 ? TS.dusk : TS.ochre, size: 46,
                       figure: "\(sign)\(abs(step))", symbol: "flame")
            .accessibilityHidden(true)
    }
}

/// Szokások: the two chains in one line, the room one tap away. The one action: „Befejezem" while the Rutin's chains
/// are unfinished, else the next habit's „Megvan" / „Rögzítem" (the room has every tick, only „Befejezem" is card-only).
private struct TSSzokasokDoor: View {
    let onRoom: (RoomEntry) -> Void
    @Environment(HabitStore.self) private var store: HabitStore?
    @State private var room = false
    @State private var wizard: SzWizardLaunch?

    var body: some View {
        Group {
            if let store { door(store) }
        }
        .fullScreenCover(item: $wizard) { l in
            if let store { SzokasVarazslo(store: store, draft: l.draft) { wizard = nil } }
        }
        .navigationDestination(isPresented: $room) {
            if let store { SzokasokRoom(store: store, onOpenLog: { onRoom($0.room) }).vkPage() }
        }
    }

    @ViewBuilder private func door(_ store: HabitStore) -> some View {
        let chains = store.chains.filter(\.isActive)
        if chains.allSatisfy({ $0.habits.isEmpty }) {
            TSDoor(.path, title: "Építsd fel a reggeli láncod",
                   line: "3 pici lépés, egymásra fűzve. Kb. 3 perc.", onOpen: { wizard = SzWizardLaunch.new(store) })
        } else {
            let lead = HabitChains.active(chains, now: Date(), eveningFrom: store.eveningLead)
            let gauges = chainGauges(chains)
            let next = lead.flatMap { HabitChains.next(in: $0, after: store.lastTicked) }
            // the habit itself is the focus: its name is the title; with none left, the perfect-day line
            let title: String = {
                if let next { return next.title }
                guard let lead else { return "Minden megvan" }
                return lead.isComplete ? lead.hue.perfect : "Minden megvan"
            }()
            let spoken = "Szokások: \(title)"
            let pending = store.lancaidPending
            if let pending, !store.lancaidRunning {
                TSDoor(.path, title: title,
                       badge: store.phase == .offline ? "nincs net" : nil,
                       actionTitle: "Befejezem a láncaid", onAction: { Task { _ = await store.applyLancaid(pending) } },
                       // the next habit's quick action stays on the door too (it was on the card under the banner)
                       secondTitle: next.map { $0.derived ? (SzLogTarget.of(metric: $0.metric) == nil ? nil : "Rögzítem") : "Megvan" } ?? nil,
                       onSecond: next.map { n in
                           n.derived
                               ? { if let t = SzLogTarget.of(metric: n.metric) { onRoom(t.room) } }
                               : { Task { await store.tick(n.key) } }
                       },
                       trailing: gauges, spoken: spoken, onOpen: { room = true })
            } else if let next, !next.derived {
                TSDoor(.path, title: title,
                       badge: store.phase == .offline ? "nincs net" : nil,
                       actionTitle: "Megvan", onAction: { Task { await store.tick(next.key) } },
                       trailing: gauges, spoken: spoken, onOpen: { room = true })
            } else if let next, next.derived, let target = SzLogTarget.of(metric: next.metric) {
                TSDoor(.path, title: title,
                       badge: store.phase == .offline ? "nincs net" : nil,
                       actionTitle: "Rögzítem", onAction: { onRoom(target.room) },
                       trailing: gauges, spoken: spoken, onOpen: { room = true })
            } else {
                TSDoor(.path, title: title,
                       badge: store.phase == .offline ? "nincs net" : nil, trailing: gauges, spoken: spoken,
                       onOpen: { room = true })
            }
        }
    }

    /// The two chains as two tiny gauges (done of total today): morning in ochre, evening in dusk.
    private func chainGauges(_ chains: [SzChainView]) -> AnyView {
        AnyView(HStack(spacing: 6) {
            ForEach(Array(chains.prefix(2))) { c in
                let morning = c.daypart == "MORNING"
                // a tiny sun / moon above each ring says which chain it is
                VStack(spacing: 2) {
                    Image(systemName: morning ? "sun.max.fill" : "moon.fill").font(.system(size: 11))
                        .foregroundStyle(morning ? TS.ochre : TS.dusk)
                    TSGauge(value: Double(c.done), range: 0...Double(max(c.total, 1)),
                            tint: morning ? TS.ochre : TS.dusk, size: 36, figure: "\(c.done)")
                }
            }
        }
        .accessibilityHidden(true))
    }
}

/// Rutin (the card and the running scene are one door): the season, its week, one line; opens the Rutin page, or the
/// wizard when there is no running Rutin yet.
private struct TSRutinDoor: View {
    @Environment(RutinHub.self) private var rutin: RutinHub?
    @Environment(EvadStore.self) private var evadStore: EvadStore?
    @State private var launch: RutinLaunch?
    @State private var page = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if RutinFeature.enabled, let rutin {
                let state = RutinCardState.of(season: evadStore?.overview?.season, week: evadStore?.overview?.head.week,
                                              saved: rutin.saved, today: RutinHub.today())
                let words = RutinMaCard(state: state, overview: evadStore?.overview, tap: {})
                let active: (week: Int, weeks: Int)? = {
                    if case .active(let w, let n) = state { return (w, n) }
                    return nil
                }()
                // the running Rutin says its week with a gauge; the other states keep their one short word
                let badge: String? = {
                    switch state {
                    case .planned(let start): "indul: \(RutinHub.day(start))"
                    case .halfDone: "félbehagyva"
                    case .ended: "véget ért"
                    default: nil
                    }
                }()
                let spoken: String = {
                    if let active { return "Rutin, \(words.title), \(active.week). hét a \(active.weeks)-ból" }
                    return ["Rutin", words.title, badge].compactMap { $0 }.joined(separator: ", ")
                }()
                // the running Rutin says its week as one segment per week under the title (no gauge, no season name)
                TSDoor(.trail, title: "Rutin", line: active == nil ? words.title : nil,
                       badge: badge, spoken: spoken,
                       below: active.map { AnyView(TSSegments(total: $0.weeks, done: $0.week)) }) {
                    switch state {
                    case .planned, .active: page = true
                    default: launch = rutin.startLaunch()
                    }
                }
                .vkZoomSource("rutin-card", radius: TS.rCard)
            }
        }
        .fullScreenCover(item: $launch) { l in if let rutin { RutinWizardCover(launch: l, hub: rutin) } }
        .navigationDestination(isPresented: $page) {
            if let rutin { RutinPage(hub: rutin).vkZoomPage("rutin-card").vkPage() }
        }
    }
}

/// Szakértők: today's leading card as one sentence; the door opens „Ma a szakértőktől" (every answer, tick, decision
/// and the check-in are there, and „all experts" leads on to their page); without a card for today it opens the page.
private struct TSSzakertokDoor: View {
    @Environment(SzakertokStore.self) private var store: SzakertokStore?
    @Environment(RitmusRouter.self) private var router: RitmusRouter?
    @State private var pageOpen = false
    @State private var todayOpen = false

    var body: some View {
        Group {
            if let store { door(store) }
        }
        .navigationDestination(isPresented: $pageOpen) {
            if let store { SzakertokPage(store: store, onClose: { pageOpen = false }).vkZoomPage("szakertok-card").vkPage() }
        }
        .sheet(isPresented: $todayOpen) {
            if let store {
                SzakertokTodaySheet(store: store, onAll: { todayOpen = false; pageOpen = true },
                                    onCheckin: router.map { r in { todayOpen = false; r.open(.checkin) } })
                    .vkSheetStyle([.large])
            }
        }
        #if DEBUG
        .task { if UserDefaults.standard.bool(forKey: "szakertokPage") { pageOpen = true } }
        .task { if UserDefaults.standard.bool(forKey: "szakertokToday") { todayOpen = true } }
        #endif
    }

    private func topicSymbol(_ e: SzExpertKey) -> String {
        switch e {
        case .edzo: "figure.strengthtraining.traditional"
        case .szomnologus: "moon.fill"
        case .taplalkozo: "fork.knife"
        case .pszichologus: "brain.head.profile"
        case .doki: "stethoscope"
        case .drill: "flame.fill"
        case .antropologus: "leaf.fill"
        case .boop: "sparkles"
        }
    }

    /// ✓ / ✕ on the door, the same answers the sheet's card gives: a tick card -> `store.tick(did:)`; an opinion ->
    /// „Így van" (`.talal`) / „Már nem igaz" (`.nemIgaz`) through `store.answer(claimID:kind:)`.
    private func yesNoButtons(_ c: SzCardData, _ store: SzakertokStore) -> some View {
        HStack(spacing: 4) {
            TSRoundButton("checkmark", label: "Igen", kind: .primary, size: 40) { respond(c, store, yes: true) }
            TSRoundButton("xmark", label: "Nem", kind: .glass, size: 40) { respond(c, store, yes: false) }
        }
        .padding(.trailing, 10)
    }

    private func respond(_ c: SzCardData, _ store: SzakertokStore, yes: Bool) {
        switch c.kind {
        case .tick: Task { await store.tick(did: yes) }
        case .confirm:
            if let id = c.claimId { Task { await store.answer(claimID: id, kind: yes ? .talal : .nemIgaz) } }
        default: break
        }
    }

    @ViewBuilder private func door(_ store: SzakertokStore) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let today = store.today {
                let d = SzMaDigest(today.cards)
                if let lead = d.lead {
                    let e = lead.expert
                    // the card says WHAT IT ASKS (the lead card's own sentence), not who; yes/no kinds carry two round buttons
                    let ask = SzakertokMaCard.copy(lead, allAnswered: d.allAnswered).text
                        .replacingOccurrences(of: "„", with: "").replacingOccurrences(of: "”", with: "")
                    let yesNo = !lead.answered && (lead.kind == .confirm || lead.kind == .tick)
                    TSDoor(.pebbles, title: ask,
                           badge: d.more > 0 ? "+\(d.more)" : nil,
                           trailing: yesNo ? AnyView(Color.clear.frame(width: 96, height: 44)) : nil,
                           mark: topicSymbol(e), markTint: TS.sageText,
                           spoken: "Szakértők: \(ask)\(d.more > 0 ? ", plusz \(d.more) további" : "")",
                           onOpen: { todayOpen = true })
                        .overlay(alignment: .trailing) {
                            if yesNo { yesNoButtons(lead, store) }
                        }
                        .vkZoomSource("szakertok-card", radius: TS.rCard)
                } else {
                    TSDoor(.pebbles, eyebrow: "Szakértők", title: "Hét szakértő figyel rád", onOpen: { pageOpen = true })
                        .vkZoomSource("szakertok-card", radius: TS.rCard)
                }
            }
            if let line = store.errorLine {
                Text(line).font(TSType.small).foregroundStyle(TS.ink2).padding(.horizontal, 4)
            }
        }
        .task { await store.load() }
    }
}

// MARK: - Entrance

private struct TSMaEnter: ViewModifier {
    let index: Int
    @State private var shown = false
    func body(content: Content) -> some View {
        content.tsRise(index, shown: shown).onAppear { shown = true }
    }
}

extension View {
    /// A section rises out of the fog once, the first time it appears (`tsRise` with its own "shown").
    fileprivate func tsMaEnter(_ index: Int) -> some View { modifier(TSMaEnter(index: index)) }
}
