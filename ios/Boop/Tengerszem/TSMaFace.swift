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
        TSMaGlance(rings: dailyScores(brief), headline: brief.map { maiCopy($0, .forma).headline },
                   waiting: waiting, past: pastDay != nil, onScore: onScore)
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

    /// Atlas's message: the brief's lines, its time, the way into the chat, and yesterday's review when it exists.
    private func tsMessage(_ brief: Brief) -> some View {
        let text = brief.brief.map(\.text).joined(separator: " ")
        let clock = maClock(brief.generatedAt)
        let review = yesterdayReview
        return TSMaMessage(text: text.isEmpty ? "Még gyűjtöm a mai képet." : text,
                           time: pastDay == nil ? "ma \(clock)" : clock,
                           yesterday: review?.preview,
                           onChat: onChat,
                           onYesterday: { yesterdayOpen = yesterdayReview })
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

/// The day's verdict on the photo, then the progress panel: Regeneráció as the big number, Terhelés and Alvás as two
/// nested glass tiles beside it (under it at the accessibility text sizes). Each opens its score page; a past day only
/// shows. (The host gives no per-day levels for the week here, so no bars.)
struct TSMaGlance: View {
    let rings: [ScoreRing]
    let headline: String?
    let waiting: Bool
    let past: Bool
    let onScore: (ScoreKind) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var lead: ScoreRing? { rings.first { $0.kind == .regeneracio } }
    private var others: [ScoreRing] { rings.filter { $0.kind != .regeneracio } }

    var body: some View {
        VStack(alignment: .leading, spacing: TS.gap) {
            greeting
            TSPanel("Mai állapot") {
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 12) {
                        if let lead { hero(lead) }
                        ForEach(others) { tile($0) }
                    }
                } else {
                    HStack(alignment: .center, spacing: 12) {
                        if let lead { hero(lead).frame(maxWidth: .infinity, alignment: .leading) }
                        VStack(spacing: 10) {
                            ForEach(others) { tile($0) }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }

    @ViewBuilder private var greeting: some View {
        if waiting {
            VStack(alignment: .leading, spacing: 8) { TSBone(230, height: 26); TSBone(150, height: 26) }
                .tsFog()
                .accessibilityHidden(true)
        } else if let headline, !headline.isEmpty {
            Text(headline)
                .font(.system(.title, design: .default).weight(.bold))
                .foregroundStyle(TS.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private func figure(_ ring: ScoreRing) -> String { ring.dialText ?? "–" }

    /// Regeneráció: the big number with its label and state.
    private func hero(_ ring: ScoreRing) -> some View {
        Button { onScore(ring.kind) } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(ring.kind.title).font(TSType.labelStrong).foregroundStyle(TS.ink2)
                if waiting {
                    TSBone(90, height: 48).tsFog()
                } else {
                    Text(figure(ring))
                        .font(TSType.hero).foregroundStyle(TS.ink)
                        .lineLimit(1).minimumScaleFactor(0.55)
                        .contentTransition(.numericText())
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)
                    if !ring.caption.isEmpty {
                        Text(ring.caption).font(TSType.small).foregroundStyle(TS.ink2)
                            .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(minHeight: TS.touch)
            .contentShape(Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(waiting ? "\(ring.kind.title), töltöm" : ring.accessibility)
        }
        .buttonStyle(TSPressStyle())
        .vkZoomSource(ShellPage.score(ring.kind), radius: TS.rInner)
        .disabled(past)
        .accessibilityHint(hint(ring))
    }

    /// Terhelés / Alvás: a nested glass tile with the number and its note.
    private func tile(_ ring: ScoreRing) -> some View {
        let shape = RoundedRectangle(cornerRadius: TS.rInner, style: .continuous)
        return Button { onScore(ring.kind) } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(ring.kind.title).font(TSType.small.weight(.semibold)).foregroundStyle(TS.ink2)
                if waiting {
                    TSBone(50, height: 22).tsFog()
                } else {
                    Text(figure(ring)).font(TSType.number).foregroundStyle(TS.ink)
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .contentTransition(.numericText())
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)
                    if !ring.caption.isEmpty {
                        Text(ring.caption).font(TSType.small).foregroundStyle(TS.ink2)
                            .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: TS.touch, alignment: .leading)
            .tsGlass(in: shape, .inner)
            .contentShape(shape)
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

/// „Atlas üzenete": its words in serif, the time beside a small painted sun, the way into the chat; and „Atlas a
/// tegnapról" as a photo card when yesterday's review exists.
struct TSMaMessage: View {
    let text: String
    let time: String
    let yesterday: String?
    let onChat: () -> Void
    let onYesterday: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: TS.gap) {
            TSPanel("Atlas üzenete") {
                TSAtlasNote(text)
                    .accessibilityLabel("Atlas üzenete: \(text)")
                HStack(spacing: 12) {
                    TSIllustration(.sun, radius: 14).frame(width: 64, height: 64)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Elkészült").font(TSType.small).foregroundStyle(TS.ink3)
                        Text(time).font(TSType.numberS).foregroundStyle(TS.ink)
                    }
                    Spacer(minLength: 0)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .tsGlass(in: RoundedRectangle(cornerRadius: TS.rInner, style: .continuous), .inner)
                .accessibilityElement(children: .combine)
                TSButton("Beszéljük meg", kind: .secondary, icon: "bubble.left.and.bubble.right", action: onChat)
                    .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
            }
            if let yesterday {
                TSPhotoCard(image: nil, eyebrow: "Tegnap", title: "Atlas a tegnapról", subtitle: yesterday,
                            symbol: "arrow.right", height: 150, fallback: .naplo, action: onYesterday)
                    .accessibilityHint("Megnyitja Atlas rövid értékelését a tegnapi napról")
            }
        }
    }
}

// MARK: - Doors (Heti tanulás · Szokások · Rutin · Szakértők)

/// Heti tanulás / „A heted": one door to the weekly page. The Monday lesson card keeps its „Rendben" (hides the card)
/// as the door's one action; „Megnézem" is the door itself.
private struct TSTanulasDoor: View {
    let onHeti: () -> Void
    let onHeted: () -> Void
    @Environment(AHetedStore.self) private var aHeted: AHetedStore?
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if let aHeted, aHeted.cardOpen {
                let week = aHeted.current ?? AHetedWeek(monday: aHeted.reviewed)
                TSDoor(.notebook, eyebrow: "A heted", title: week.memoir?.title ?? "Átnézzük a hetedet",
                       line: week.asks.isEmpty ? "Elolvasod két perc alatt" : "\(week.asks.count) gyors kérdés vár",
                       badge: aHeted.range, onOpen: onHeted)
                    .vkZoomSource(ShellPage.aHeted, radius: TS.rCard)
            } else if let card = testadatok?.card {
                TSDoor(.notebook, eyebrow: "Heti tanulás", title: tdCardHeadline(card),
                       line: "\(tdKcal(card.appliedBaseKcal - card.stepKcal)) → \(tdKcal(card.appliedBaseKcal)) kcal",
                       badge: tdWeekRange(card.weekStart),
                       actionTitle: "Rendben", onAction: { Task { await testadatok?.dismissCard() } },
                       onOpen: onHeti)
                    .vkZoomSource(ShellPage.testadatok(.het), radius: TS.rCard)
            }
        }
        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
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
            TSDoor(.path, eyebrow: "Szokások", title: "Építsd fel a reggeli láncod",
                   line: "3 pici lépés, egymásra fűzve. Kb. 3 perc.", onOpen: { wizard = SzWizardLaunch.new(store) })
        } else {
            let lead = HabitChains.active(chains, now: Date(), eveningFrom: store.eveningLead)
            let title = chains.prefix(2).map { c -> String in
                if let n = c.streak?.streakDays, n > 0 { return "\(c.title) \(n) nap" }
                return "\(c.title) \(c.done)/\(c.total)"
            }.joined(separator: " · ")
            let next = lead.flatMap { HabitChains.next(in: $0, after: store.lastTicked) }
            let line: String? = {
                if let next { return "Most jön: \(next.title)" }
                guard let lead else { return nil }
                return lead.isComplete ? lead.hue.perfect : "Minden megvan, amit most tehetsz"
            }()
            let pending = store.lancaidPending
            if let pending, !store.lancaidRunning {
                TSDoor(.path, eyebrow: "Szokások", title: title, line: line,
                       badge: store.phase == .offline ? "nincs net" : nil,
                       actionTitle: "Befejezem a láncaid", onAction: { Task { _ = await store.applyLancaid(pending) } },
                       // the next habit's quick action stays on the door too (it was on the card under the banner)
                       secondTitle: next.map { $0.derived ? (SzLogTarget.of(metric: $0.metric) == nil ? nil : "Rögzítem") : "Megvan" } ?? nil,
                       onSecond: next.map { n in
                           n.derived
                               ? { if let t = SzLogTarget.of(metric: n.metric) { onRoom(t.room) } }
                               : { Task { await store.tick(n.key) } }
                       },
                       onOpen: { room = true })
            } else if let next, !next.derived {
                TSDoor(.path, eyebrow: "Szokások", title: title, line: line,
                       badge: store.phase == .offline ? "nincs net" : nil,
                       actionTitle: "Megvan", onAction: { Task { await store.tick(next.key) } },
                       onOpen: { room = true })
            } else if let next, next.derived, let target = SzLogTarget.of(metric: next.metric) {
                TSDoor(.path, eyebrow: "Szokások", title: title, line: line,
                       badge: store.phase == .offline ? "nincs net" : nil,
                       actionTitle: "Rögzítem", onAction: { onRoom(target.room) }, onOpen: { room = true })
            } else {
                TSDoor(.path, eyebrow: "Szokások", title: title, line: line,
                       badge: store.phase == .offline ? "nincs net" : nil, onOpen: { room = true })
            }
        }
    }
}

/// Rutin (the card and the running scene are one door): the season, its week, one line; opens the Rutin page, or the
/// wizard when there is no running Rutin yet.
private struct TSRutinDoor: View {
    @Environment(RutinHub.self) private var rutin: RutinHub?
    @Environment(EvadStore.self) private var evadStore: EvadStore?
    @State private var launch: RutinLaunch?
    @State private var page = false

    var body: some View {
        Group {
            if RutinFeature.enabled, let rutin {
                let state = RutinCardState.of(season: evadStore?.overview?.season, week: evadStore?.overview?.head.week,
                                              saved: rutin.saved, today: RutinHub.today())
                let words = RutinMaCard(state: state, overview: evadStore?.overview, tap: {})
                let badge: String? = {
                    switch state {
                    case .active(let w, let n): "\(w). hét / \(n)"
                    case .planned(let start): "indul: \(RutinHub.day(start))"
                    case .halfDone: "félbehagyva"
                    case .ended: "véget ért"
                    case .none: nil
                    }
                }()
                TSDoor(.trail, eyebrow: "Rutin", title: words.title, line: words.line.isEmpty ? nil : words.line,
                       badge: badge) {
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

    @ViewBuilder private func door(_ store: SzakertokStore) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let today = store.today {
                let d = SzMaDigest(today.cards)
                if let lead = d.lead {
                    let t = SzakertokMaCard.copy(lead, allAnswered: d.allAnswered)
                    let e = (d.lead ?? d.experiment)?.expert ?? .boop
                    TSDoor(.pebbles, eyebrow: e == .boop ? "Szakértők" : "Szakértők · \(e.name)", title: t.text, line: t.label,
                           badge: d.more > 0 ? "+\(d.more) további" : nil, onOpen: { todayOpen = true })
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
