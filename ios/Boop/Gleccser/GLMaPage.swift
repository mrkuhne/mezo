import SwiftUI
import BoopCore
import BoopDesign

/// **Ma** in the Gleccser look (mezo-r36n9.430): what do I need to know today. The same data, tasks, sheets and
/// routes as `MaPage` — only the composition is new: the shared header and week core, Atlas's sentence and the
/// three lenses on the open atmosphere (glance), the message, the day's tiles and the timeline on frost (explore),
/// everything deeper behind a tap. The picked day is the shell's shared `GLDay`.
struct GLMaPage: View {
    let onScore: (ScoreKind) -> Void
    let onTab: (VKTab) -> Void
    let onEtel: () -> Void
    let onRoom: (RoomEntry) -> Void
    let onChat: () -> Void
    var onHeti: () -> Void = {}
    var onHeted: () -> Void = {}

    @Environment(GLDay.self) private var glDay: GLDay?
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
    @State private var etel = EtelStore()
    @State private var kaja: KajaDay?
    /// A past day (`yyyy-MM-dd`) and its brief once it is here; nil = the live day (the store's brief).
    @State private var pastYmd: String?
    @State private var pastBrief: Brief?
    @State private var pastFailed = false
    @State private var calendarOpen = false
    @State private var yesterdayOpen: DayReview?

    private var waiting: Bool { brief == nil && (ReviewSwitch.holdLoading || morning?.loading ?? false || (pastYmd != nil && !pastFailed)) }
    private var brief: Brief? { ReviewSwitch.holdLoading ? nil : pastYmd == nil ? morning?.brief : pastBrief }
    private var shown: String { pastYmd ?? GLDay.today() }
    private var isToday: Bool { pastYmd == nil }

    var body: some View {
        GLScaffold(page: "Ma", shortDate: GLDates.short(shown), tint: .ma, onCalendar: { calendarOpen = true },
                   onRefresh: { @MainActor in await refresh() }) {
            GLHeader(page: "Ma", dateLine: isToday ? GLDates.long(shown) : GLDates.headLine(shown), tint: .ma,
                     object: .globe, backToToday: isToday ? nil : { choose(nil) }) {
                GLIconButton("calendar", label: "Naptár") { calendarOpen = true }
                GLIconButton("person.crop.circle", label: "Fiók") { openAccount() }
            }
            GLCore(days: weekDays, tint: .ma, onPick: { choose($0) },
                   onWeek: { choose(GLDates.swipe(from: shown, by: $0, lockFuture: true)) })
            glance.id("glance")
            if waiting { GLSkeletonPage(label: "A nap betöltése folyamatban").transition(.opacity) }
            ForEach(Array(sections.enumerated()), id: \.element) { i, s in section(s).glReveal(i) }
            if brief == nil, !waiting, isToday, problemNote == nil { emptyPane(napEmptyState(link)) }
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
        .animation(reduceMotion ? nil : GLMotion.component, value: testadatok?.card)
        .animation(reduceMotion ? nil : GLMotion.fade, value: waiting)
        .onChange(of: scenePhase) { _, p in if p == .active { Task { await refreshQuiet() } } }
        .connectCover(link, isPresented: $connecting)
        .onChange(of: ritmus?.mealDraftsTick) { Task { await loadFood() } }
        .onChange(of: glDay?.ymd, initial: true) { _, ymd in adopt(ymd) }
        .sheet(item: $yesterdayOpen) { review in
            NapErtekelesSheet(review: review,
                              eyebrow: NaploDate.label(review.date, today: evadToday(BoopClock.now()), calendar: .current),
                              onAsk: { yesterdayOpen = nil; onChat() })
                .vkSheetStyle([.large])
        }
        .task(id: dayReviews?.yesterday) { if let dayReviews { await dayReviews.load(dayReviews.yesterday) } }
        .sheet(isPresented: $calendarOpen) {
            VKCalendarSheet(selected: GLDay.date(shown) ?? Date(), hue: .glacier, latest: Date()) { picked in
                calendarOpen = false
                choose(GLDay.ymd(picked))
            }
            .vkSheetStyle()
        }
        #if DEBUG
        // Simulator review: `-maCalendar YES` opens the calendar.
        .task { if UserDefaults.standard.bool(forKey: "maCalendar") { calendarOpen = true } }
        #endif
    }

    // MARK: - Data

    private func loadFood() async {
        guard let food else { return }
        async let k = try? food.kajaDay(on: Date(), week: false)
        await etel.loadDay(food: food, now: Date())
        kaja = await k
    }

    /// The page coming back to the front: everything the old page refreshed.
    private func refreshQuiet() async {
        await vitals?.load(); await loadFood(); await testadatok?.loadCard(); await aHeted?.load(); await szakertok?.load()
        if SzokasokFeature.enabled { await szokasok?.refresh() }
        if let dayReviews { await dayReviews.load(dayReviews.yesterday, force: true) }
    }

    /// Pull to refresh: the day's brief too.
    private func refresh() async {
        if let ymd = pastYmd { load(ymd) } else { await morning?.load(date: Date()) }
        await refreshQuiet()
    }

    /// The owner picks a day here (the core, the calendar, „Vissza a mai napra”): it becomes the shell's day.
    private func choose(_ ymd: String?) {
        if let glDay { glDay.pick(ymd) } else { adopt(ymd) }
    }

    /// The shell's day arrives here. Ma has no future: a day after today shows today, and the shell's day stays.
    private func adopt(_ ymd: String?) {
        let today = GLDay.today()
        let day = ymd.flatMap { $0 >= today ? nil : $0 }
        guard day != pastYmd else { return }
        pastYmd = day
        pastBrief = nil
        pastFailed = false
        if let day { load(day) }
    }

    private func load(_ ymd: String) {
        guard let morning else { return }
        pastFailed = false
        Task {
            do {
                let b = try await morning.brief(for: ymd)
                if pastYmd == ymd { pastBrief = b }
            } catch {
                if pastYmd == ymd { pastFailed = true }
            }
        }
    }

    private var weekDays: [GLCoreDay] {
        let today = GLDay.today()
        let regen = dailyScores(morning?.brief).first { $0.kind == .regeneracio }?.fraction
        return GLDates.week(selected: shown, lockFuture: true, level: { $0 == today ? regen : nil })
    }

    // MARK: - Glance: Atlas's sentence and the three lenses, on the open atmosphere

    private var glance: some View {
        VStack(alignment: .leading, spacing: GL.s6) {
            if waiting {
                VStack(alignment: .leading, spacing: 10) { GLBone(width: 250, height: 22, radius: 11); GLBone(width: 170, height: 22, radius: 11) }
                    .glGlint().accessibilityHidden(true)
            } else if let brief {
                let head = maiCopy(brief, .forma).headline
                if !head.isEmpty {
                    Text(head).font(GLType.reading).foregroundStyle(GL.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .transition(.opacity)
                }
            }
            lenses
        }
    }

    @ViewBuilder private var lenses: some View {
        let rings = dailyScores(brief)
        if typeSize.isAccessibilitySize {
            VStack(spacing: GL.s3) { ForEach(rings) { lensButton($0, size: 76, row: true) } }
        } else {
            HStack(alignment: .top, spacing: 8) {
                ForEach(rings) { ring in
                    let big = ring.kind == .regeneracio
                    lensButton(ring, size: big ? 122 : 94, row: false)
                        .padding(.top, big ? 0 : 20)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func lensButton(_ ring: ScoreRing, size: CGFloat, row: Bool) -> some View {
        Button { onScore(ring.kind) } label: { GLMaLens(ring: ring, size: size, row: row, waiting: waiting) }
            .buttonStyle(GLPressStyle())
            .vkZoomSource(ShellPage.score(ring.kind), radius: size / 2)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(waiting ? "\(ring.kind.title), töltöm" : ring.accessibility)
            .accessibilityHint("Megnyitja a \(ring.kind.title) részleteit")
            .accessibilityAddTraits(.isButton)
            .disabled(!isToday)
    }

    // MARK: - Sections

    private var rutinState: RutinCardState? {
        guard isToday, RutinFeature.enabled, let rutin else { return nil }
        return RutinCardState.of(season: evadStore?.overview?.season, week: evadStore?.overview?.head.week,
                                 saved: rutin.saved, today: RutinHub.today())
    }

    private var sections: [MaSection] {
        maSections(isToday: isToday, hasBrief: brief != nil, hasTanulasCard: testadatok?.card != nil || aHeted?.cardOpen == true,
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
            if let note = problemNote {
                GLProblem(note) { if let ymd = pastYmd { load(ymd) } else { Task { await morning?.load(date: Date()) } } }
            }
        case .boop:
            if let brief { atlasPane(brief).id("atlas") }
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
                GLMaDay(brief: brief, kajaPoints: isToday ? kaja?.score : nil, today: isToday,
                        vitals: isToday ? vitals : nil, onEtel: onEtel,
                        onSport: { onTab(.edzes) }, onHealth: { onTab(.test) }).id("mid")
            }
        case .timeline:
            if let brief { GLMaTimeline(entries: dayTimeline(brief), brief: brief).id("bottom") }
        }
    }

    /// Atlas's message: the day's words on frost, one tap into the conversation, yesterday's review under a rule.
    private func atlasPane(_ brief: Brief) -> some View {
        let text = brief.brief.map(\.text).joined(separator: " ")
        let review = yesterdayReview
        return VStack(alignment: .leading, spacing: 0) {
            Button(action: onChat) {
                VStack(alignment: .leading, spacing: GL.s3) {
                    HStack(spacing: 10) {
                        GLAtlasOrb(size: 28)
                        Text("Atlas üzenete").glLabel(GL.ink2)
                        Spacer(minLength: 8)
                        Text(isToday ? "ma \(maClock(brief.generatedAt))" : maClock(brief.generatedAt))
                            .font(GLType.caption).monospacedDigit().foregroundStyle(GL.ink3)
                    }
                    Text(text.isEmpty ? "Még gyűjtöm a mai képet." : text)
                        .font(GLType.body).foregroundStyle(GL.ink).lineSpacing(4)
                        .lineLimit(typeSize.isAccessibilitySize ? 12 : 7)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: 6) {
                        Text("Beszéljük meg").font(GLType.button)
                        Image(systemName: "arrow.right").font(.footnote.weight(.bold))
                    }
                    .foregroundStyle(GL.azure)
                    .padding(.top, 2)
                }
                .padding(18)
                .contentShape(.rect)
            }
            .buttonStyle(GLPressStyle())
            .accessibilityElement(children: .combine)
            .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
            if let review {
                GLDivider(inset: 18)
                Button { yesterdayOpen = review } label: {
                    GLRow("clock.arrow.circlepath", title: "Atlas a tegnapodról", note: review.preview, arrow: true)
                        .padding(.horizontal, 18).padding(.vertical, 8)
                }
                .buttonStyle(GLPressStyle())
                .accessibilityHint("Megnyitja Atlas rövid értékelését a tegnapi napról")
            }
        }
        .glFrost()
    }

    private var yesterdayReview: DayReview? {
        guard isToday, let dayReviews else { return nil }
        return dayReviews.review(for: dayReviews.yesterday)
    }

    private var problemNote: String? {
        if pastYmd != nil { return pastFailed ? "Ezt a napot most nem érem el." : nil }
        guard let morning, let problem = morning.problem else { return nil }
        let offline = problem == .offline
        if morning.brief != nil { return offline ? "Nem frissült — nincs net." : "Nem frissült." }
        return offline ? "Nincs net — amint visszajön, betöltöm a napot." : "Most nem érem el Atlast."
    }

    /// No brief yet (not connected, first sync, learning, no calendar): the day's state and its one way forward.
    private func emptyPane(_ state: NapEmptyState) -> some View {
        let copy = napCopy(state)
        return GLEmpty(symbol: "sun.horizon", title: copy.title, text: copy.sentence, action: copy.action) {
            switch state {
            case .notConnected: connecting = true
            case .offline, .syncFailed: Task { await link?.syncNow() }
            default: break
            }
        }
    }
}

// MARK: - One of the three lenses with its name and line

struct GLMaLens: View {
    let ring: ScoreRing
    var size: CGFloat
    var row = false
    var waiting = false

    var body: some View {
        if row {
            HStack(spacing: GL.s4) { lens; words(.leading) ; Spacer(minLength: 0) }
                .padding(.horizontal, 14).padding(.vertical, 12).glFrost(radius: GL.rTile, level: .low, shadow: false)
        } else {
            VStack(spacing: 10) { lens; words(.center) }
        }
    }

    private var lens: some View {
        GLLens(value: ring.fraction, text: ring.percent.map { "\($0)" } ?? "–", tint: ring.kind.glTint, size: size,
               band: ring.dialBand.map { ($0.lowerBound / 100)...($0.upperBound / 100) }, over: ring.over)
    }

    private func words(_ alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(ring.kind.title).font(GLType.strong).foregroundStyle(GL.ink).lineLimit(1).minimumScaleFactor(0.7)
            if waiting { GLBone(width: 62, height: 10).glGlint().padding(.top, 4) } else {
                Text(ring.caption).font(GLType.text(12.5, .medium, relativeTo: .caption)).foregroundStyle(GL.ink2)
                    .multilineTextAlignment(alignment == .center ? .center : .leading)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - „A mai napod”: Étel wide, Mozgás and Egészség side by side

struct GLMaDay: View {
    let brief: Brief
    let kajaPoints: Int?
    let today: Bool
    let vitals: VitalsStore?
    let onEtel: () -> Void
    let onSport: () -> Void
    let onHealth: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: GL.s3) {
            GLSection(today ? "A mai napod" : "A nap")
            etelPane
            if typeSize.isAccessibilitySize || !today {
                sportTile
                if today { GLMaHealthTile(vitals: vitals, onOpen: onHealth) }
            } else {
                HStack(alignment: .top, spacing: GL.s3) {
                    sportTile.frame(maxHeight: .infinity)
                    GLMaHealthTile(vitals: vitals, onOpen: onHealth).frame(maxHeight: .infinity)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // Étel: the day's energy against its target, the three macros under it.
    private var etelPane: some View {
        let d = brief.day
        let share = Double(d.kcalSoFar) / max(Double(d.kcalTarget), 1)
        return Button(action: onEtel) {
            VStack(alignment: .leading, spacing: GL.s4) {
                HStack(spacing: 10) {
                    GLBead("fork.knife", tint: GLTint.etel.strong, size: 34)
                    Text("Étel").font(GLType.title).foregroundStyle(GL.ink)
                    Spacer(minLength: 8)
                    if let kajaPoints { GLStatus("\(kajaPoints) pont") }
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(GL.ink3)
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(maThousands(d.kcalSoFar)).font(GLType.numberXL).monospacedDigit().foregroundStyle(GL.ink)
                            .contentTransition(.numericText())
                        Text("/ \(maThousands(d.kcalTarget)) kcal").font(GLType.callout).foregroundStyle(GL.ink2)
                    }
                    .lineLimit(1).minimumScaleFactor(0.6)
                    GLLevel(share, tint: .etel, height: 9, over: share > 1.08)
                }
                HStack(alignment: .top, spacing: GL.s4) {
                    macro("Fehérje", d.proteinG, Double(d.proteinG) / max(Double(d.proteinTarget), 1), GL.protein)
                    macro("Szénhidrát", d.carbsG, Double(d.carbsG) / max(Double(d.kcalTarget) * 0.5 / 4, 1), GL.carbs)
                    macro("Zsír", d.fatG, Double(d.fatG) / max(Double(d.kcalTarget) * 0.3 / 9, 1), GL.fat)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(GLPressStyle())
        .glFrost()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Étel: \(d.kcalSoFar) a \(d.kcalTarget) kilokalóriából. Fehérje \(d.proteinG) gramm, szénhidrát \(d.carbsG) gramm, zsír \(d.fatG) gramm\(kajaPoints.map { ". \($0) pont" } ?? "")")
        .accessibilityHint("Megnyitja az Étel oldalt")
        .accessibilityAddTraits(.isButton)
    }

    private func macro(_ name: String, _ grams: Int, _ share: Double, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("\(grams)").font(GLType.numberM).monospacedDigit().foregroundStyle(GL.ink)
                Text("g").font(GLType.caption).foregroundStyle(GL.ink3)
            }
            GLLevel(share, tint: GLTint(strong: color, soft: color.opacity(0.55)), height: 5)
            Text(name).font(GLType.text(12, .semibold, relativeTo: .caption)).foregroundStyle(GL.ink2).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // Mozgás: today's workout — or, with no gym session, the first sport; „Indítás” at hand today, steps under it.
    private struct Item { let title: String; let detail: String; let time: String?; let done: Bool; let gym: Bool }

    private var item: Item? {
        let d = brief.day
        if let s = d.session {
            let minutes = s.done ? s.doneMinutes ?? s.minutes : s.minutes
            let detail = [s.exercises.isEmpty ? nil : "\(s.exercises.count) gyakorlat", minutes.map { "kb. \($0) perc" }]
                .compactMap { $0 }.joined(separator: " · ")
            return Item(title: s.title, detail: detail, time: s.time ?? s.plannedTime, done: s.done, gym: true)
        }
        if let sp = d.sport.first {
            let minutes = sp.done ? sp.doneMinutes ?? sp.minutes : sp.minutes
            return Item(title: SportKind(wire: sp.sport).name, detail: minutes.map { "\($0) perc" } ?? "", time: sp.time,
                        done: sp.done, gym: false)
        }
        return nil
    }

    private var sportTile: some View {
        let d = brief.day
        let it = item
        return Button(action: onSport) {
            VStack(alignment: .leading, spacing: GL.s3) {
                HStack(spacing: 8) {
                    GLBead(it?.gym == false ? "figure.run" : "dumbbell.fill", tint: GLTint.edzes.strong, size: 34)
                    Text("Mozgás").glLabel(GL.ink2)
                    Spacer(minLength: 4)
                    if let t = it?.time { Text(t).font(GLType.caption).monospacedDigit().foregroundStyle(GL.ink3) }
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(it?.title ?? (today ? "Ma pihenőnap" : "Pihenőnap")).font(GLType.title).foregroundStyle(GL.ink)
                        .lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.leading)
                    if let it, !it.detail.isEmpty {
                        Text(it.detail).font(GLType.caption).foregroundStyle(GL.ink2).lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
                if let it, it.done {
                    GLStatus("Kész", kind: .good)
                } else if it != nil, today {
                    HStack(spacing: 6) {
                        Image(systemName: "play.fill").font(.caption2)
                        Text("Indítás").font(GLType.button)
                    }
                    .foregroundStyle(GL.onFill)
                    .padding(.horizontal, 16).frame(minHeight: 38)
                    .background(Capsule().fill(LinearGradient(colors: [GL.fillA, GL.fillB], startPoint: .leading, endPoint: .trailing)))
                }
                if let steps = d.steps {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("\(maThousands(steps)) lépés").font(GLType.caption).monospacedDigit().foregroundStyle(GL.ink2)
                        GLLevel(Double(steps) / Double(max(d.stepsGoal, 1)), tint: .edzes, height: 5)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .contentShape(.rect)
        }
        .buttonStyle(GLPressStyle())
        .glFrost(radius: GL.rPane)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sportAccessibility)
        .accessibilityHint("Megnyitja az Edzés oldalt")
        .accessibilityAddTraits(.isButton)
    }

    private var sportAccessibility: String {
        let d = brief.day
        var parts = ["Mozgás"]
        if let it = item { parts.append("\(it.title)\(it.time.map { ", \($0)" } ?? "")\(it.detail.isEmpty ? "" : ", \(it.detail)")\(it.done ? ", kész" : "")") }
        else { parts.append(today ? "ma pihenőnap" : "pihenőnap") }
        if let steps = d.steps { parts.append("\(steps) lépés a \(d.stepsGoal)-ből") }
        return parts.joined(separator: ". ")
    }
}

/// Egészség: how many of the watched values sit in the usual range, as a small lens; the gap states in words.
struct GLMaHealthTile: View {
    let vitals: VitalsStore?
    let onOpen: () -> Void
    @Environment(SulyStore.self) private var suly: SulyStore?
    @Environment(MorningStore.self) private var morning: MorningStore?

    var body: some View {
        let today = vitals?.today.isEmpty == false ? vitals!.today : testDay(Date())
        let summary = maHealthSummary(bodyInputs(vitals: vitals, suly: suly?.snapshot, brief: morning?.brief, today: today),
                                      load: testLoad(vitals))
        let headline = summary.map { bodySummaryText($0).headline } ?? gapHeadline
        let sub = summary.map(maHealthSub) ?? gapSub
        let waiting = if summary == nil, case .loading = gap { true } else { false }
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: GL.s3) {
                HStack(spacing: 8) {
                    GLBead("waveform.path.ecg", tint: GLTint.test.strong, size: 34)
                    Text("Egészség").glLabel(GL.ink2)
                    Spacer(minLength: 4)
                    if let summary {
                        GLLens(value: Double(summary.normal) / Double(max(summary.checked, 1)),
                               text: "\(summary.normal)/\(summary.checked)", tint: .test, size: 46)
                    }
                }
                if waiting {
                    VStack(alignment: .leading, spacing: 8) { GLBone(width: 120, height: 16); GLBone(width: 90, height: 11) }
                        .glGlint()
                } else {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(headline).font(GLType.title).foregroundStyle(GL.ink)
                            .lineLimit(3).minimumScaleFactor(0.8).multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(sub).font(GLType.caption).foregroundStyle(GL.ink2).lineLimit(4).multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .contentShape(.rect)
        }
        .buttonStyle(GLPressStyle())
        .glFrost(radius: GL.rPane)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Egészségfigyelő: \(headline). \(sub)")
        .accessibilityHint("Megnyitja a Test oldalt")
        .accessibilityAddTraits(.isButton)
        // the scale's values count too: read the Súly snapshot once, after the page has settled (never at launch itself)
        .task(id: suly != nil) {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            await suly?.load()
        }
    }

    /// Why there is no summary: still loading, no Health data, no measurement from last night yet, or still learning.
    private enum Gap { case loading, unavailable, noMeasurement, learning(have: Int) }

    private var gap: Gap {
        guard let vitals, vitals.loaded else { return .loading }
        if vitals.unavailable { return .unavailable }
        let watched = VitalKind.watched.compactMap { vitals.readings[$0] }
        if watched.contains(where: { $0.normal != nil }) { return .noMeasurement }
        if let have = watched.compactMap(\.calibrating?.have).max() { return .learning(have: have) }
        return .unavailable
    }

    private var gapHeadline: String {
        switch gap {
        case .loading: "Betöltöm…"
        case .unavailable: "Nem látom az Egészség adataidat"
        case .noMeasurement: "Az éjszakáról még nincs mérés"
        case .learning: "Még tanulom a szokásodat"
        }
    }

    private var gapSub: String {
        switch gap {
        case .loading: "Az Egészség adataidat olvasom."
        case .unavailable: "Ha az óra és az Egészség app adatot ad, itt látod."
        case .noMeasurement: "Ha az óra szinkronizált, itt látod, a szokásos tartományban vagy-e."
        case .learning(let have): "\(have)/\(vitalsDaysNeeded) nap — egy hét után látom, mi a szokásos."
        }
    }
}

// MARK: - Idővonal: the day along one line

struct GLMaTimeline: View {
    let entries: [TimelineEntry]
    var brief: Brief?

    var body: some View {
        VStack(alignment: .leading, spacing: GL.s3) {
            GLSection("Idővonal")
            GLPane(padding: 16) {
                if entries.isEmpty {
                    Text("Ma még nem történt semmi.").font(GLType.callout).foregroundStyle(GL.ink2)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(entries.enumerated()), id: \.element.id) { i, e in
                            row(e, first: i == 0, last: i == entries.count - 1)
                        }
                    }
                }
            }
        }
    }

    private func row(_ e: TimelineEntry, first: Bool, last: Bool) -> some View {
        let color = e.kind.glColor
        return HStack(alignment: .top, spacing: 12) {
            Text(e.time).font(GLType.caption).monospacedDigit().foregroundStyle(e.planned ? GL.ink3 : GL.ink2)
                .frame(width: 44, alignment: .leading).padding(.top, 9)
            // the line with the moment's bead: full when it happened, a ring while it is only planned
            VStack(spacing: 0) {
                Rectangle().fill(first ? Color.clear : GL.hairline).frame(width: 2, height: 9)
                ZStack {
                    Circle().fill(e.planned ? GL.frostHigh : color.opacity(0.18)).frame(width: 30, height: 30)
                    Circle().strokeBorder(e.planned ? GL.ink3.opacity(0.5) : color.opacity(0.55),
                                          style: StrokeStyle(lineWidth: 1.2, dash: e.planned ? [3, 3] : []))
                        .frame(width: 30, height: 30)
                    Image(systemName: e.kind.symbol).font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(e.planned ? GL.ink3 : color)
                }
                Rectangle().fill(last ? Color.clear : GL.hairline).frame(width: 2).frame(maxHeight: .infinity)
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(e.title).font(GLType.strong).foregroundStyle(e.planned ? GL.ink2 : GL.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if !e.detail.isEmpty {
                    Text(e.detail).font(GLType.caption).foregroundStyle(GL.ink3).fixedSize(horizontal: false, vertical: true)
                }
                if let m = meal(e) {
                    HStack(spacing: 10) {
                        chip("\(maThousands(m.kcal))", "kcal", GL.amber)
                        chip("\(m.proteinG)", "g fehérje", GL.protein)
                    }
                    .padding(.top, 3)
                }
            }
            .padding(.top, 8).padding(.bottom, last ? 0 : 14)
            Spacer(minLength: 4)
            if let s = score(e) {
                GLLens(value: Double(s) / 100, text: "\(s)", tint: .naplo, size: 40).padding(.top, 4)
            } else if e.planned {
                Text("terv").glLabel().padding(.top, 12)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibility(e))
    }

    private func chip(_ value: String, _ unit: String, _ color: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(value).font(GLType.caption).monospacedDigit().foregroundStyle(GL.ink)
            Text(unit).font(GLType.text(12, .medium, relativeTo: .caption)).foregroundStyle(GL.ink3)
        }
    }

    private func meal(_ e: TimelineEntry) -> (kcal: Int, proteinG: Int)? {
        guard e.kind == .meal, let brief, let i = Int(e.id.dropFirst("meal-".count)), brief.day.meals.indices.contains(i)
        else { return nil }
        let m = brief.day.meals[i]
        return (m.kcal, m.proteinG)
    }

    /// The night's Alvás score on the sleep entry; the others carry no score of their own.
    private func score(_ e: TimelineEntry) -> Int? {
        guard e.kind == .sleep else { return nil }
        return dailyScores(brief).first { $0.kind == .alvas }?.percent.map { min($0, 100) }
    }

    private func accessibility(_ e: TimelineEntry) -> String {
        var parts = ["\(e.time), \(e.title)"]
        if !e.detail.isEmpty { parts.append(e.detail) }
        if let m = meal(e) { parts.append("\(m.kcal) kilokalória, \(m.proteinG) gramm fehérje") }
        if let s = score(e) { parts.append("alvás \(s) pont") }
        if e.planned { parts.append("tervezett") }
        return parts.joined(separator: ". ")
    }
}

extension TimelineEntry.Kind {
    /// The moment's colour in the cold family: nights violet, check-ins azure, food mint, movement cyan.
    var glColor: Color {
        switch self {
        case .sleep, .bedtime: GLTint.test.strong
        case .checkin: GLTint.naplo.strong
        case .meal: GLTint.etel.strong
        case .workout, .sport: GLTint.edzes.strong
        }
    }
}

extension ScoreKind {
    /// The score's own cold hue: load is Edzés's cyan, recovery Ma's azure, sleep Test's violet.
    var glTint: GLTint {
        switch self {
        case .terheles: .edzes
        case .regeneracio: .ma
        case .alvas: .test
        }
    }
}
