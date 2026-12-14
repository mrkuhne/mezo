import SwiftUI
import BoopCore
import BoopDesign

/// **Napló in the Menta look** — „Hogyan vagyok, mi történt velem?”. Same data, same stores and same environment
/// actions as `NaploPage`; the day is the shared `MentaDay`. Top to bottom: the hero (how the day stands, the one
/// door to the check-in or the evening close), three tiles, the four check-ins, the day against the person's own
/// average, the journal, the marks and water, the automatic numbers, the week, „A heted”.
/// Presentations (the journal sheet, the catch-up cover) hang on this root; the check-in, the close and the quick
/// sheets still go through `openPick` (boop-ios.md §9).
struct MentaNaploPage: View {
    let onTab: (VKTab) -> Void
    var onHeted: () -> Void = {}

    @Environment(MentaDay.self) private var day
    @Environment(AHetedStore.self) private var aHeted: AHetedStore?
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(RitmusEnvironment.self) private var env: RitmusEnvironment?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(DayReviewStore.self) private var dayReviews: DayReviewStore?
    @Environment(\.foodClient) private var food
    @Environment(\.openPick) private var openPick
    @Environment(\.scenePhase) private var scenePhase

    @State private var etel = EtelStore()
    @State private var kaja: KajaDay?
    @State private var pastBrief: Brief?
    @State private var markNote: String?
    @State private var openSlot: String?
    @State private var journalOpen = false
    @State private var journalNote: String?
    @State private var catchUpCover: NaploFourCover?

    // MARK: the selected day

    /// nil = today (the page's old convention); the shared day says today with nil, and a stale „today” is a past day.
    private var selected: String? {
        guard let env, let k = day.pickedKey, k != env.today else { return nil }
        return k
    }

    private func shown(_ env: RitmusEnvironment) -> String { selected ?? env.today }

    var body: some View {
        MTPage(tab: .naplo, marks: env.map(entryMarks) ?? [:], onRefresh: { await refresh() }) {
            if let env {
                content(env)
            } else {
                loading
            }
        }
        .task(id: env.map(ObjectIdentifier.init)) {
            #if DEBUG
            if let d = UserDefaults.standard.string(forKey: "naploDay"), env != nil { day.pick(key: d) }
            if UserDefaults.standard.bool(forKey: "mtJournal"), env != nil {
                try? await Task.sleep(for: .milliseconds(700))
                journalOpen = true
            }
            #endif
            await refresh()
        }
        .task(id: "\(selected ?? "")|\(env != nil)|\(dayReviews != nil)") {
            if let env, let d = selected, d != env.today { await dayReviews?.load(d) }
        }
        .onChange(of: day.pickedKey) {
            pastBrief = nil; markNote = nil; journalNote = nil; openSlot = nil
            kaja = nil   // never the previous day's score under the new date
            Task { await loadFood(); await loadPastBrief() }
        }
        .onChange(of: scenePhase) { _, p in if p == .active { Task { await refresh() } } }
        .onChange(of: env?.mealDraftsTick) { Task { await loadFood() } }
        .sheet(isPresented: $journalOpen) {
            if let env {
                MentaJournalSheet(env: env, initial: journalStart(env)) { note in
                    journalNote = note
                    journalOpen = false
                } onClose: { journalOpen = false }
                .mtSheet()
            }
        }
        .fullScreenCover(item: $catchUpCover) { c in
            if let env {
                if let moment = CheckInMoment.allCases.first(where: { $0.slotId == c.slot }) {
                    CheckinView(env: env, catchUp: .init(date: c.date, moment: moment)) { catchUpCover = nil }
                } else {
                    EsteView(env: env, brief: c.date == env.today ? morning?.brief : pastBrief, date: c.date == env.today ? nil : c.date) {
                        catchUpCover = nil
                    }
                }
            }
        }
    }

    // MARK: loading (the same guards as the page it replaces)

    private func refresh() async {
        async let f: Void = loadFood()
        async let n: Void = env?.refreshNaplo() ?? ()
        async let m: Void = env?.refreshDayMarks() ?? ()
        async let p: Void = loadPastBrief()
        _ = await (f, n, m, p)
    }

    private func loadFood() async {
        guard let food, let env else { return }
        let d = shown(env)
        let when = d == env.today ? BoopClock.now() : (NaploCatchUpModel.noon(d, calendar: env.calendar) ?? BoopClock.now())
        async let k = try? food.kajaDay(on: when, week: false)
        await etel.loadDay(food: food, now: when)
        let result = await k
        if shown(env) == d { kaja = result }   // a late answer for a day no longer picked is dropped
    }

    private func loadPastBrief() async {
        guard let env, let morning, let d = selected, d != env.today else { return }
        let b = try? await morning.brief(for: d)
        if selected == d { pastBrief = b }
    }

    /// The dots under the days: the last 90 that hold a check-in, a close or a journal line. Leaf = the day was closed,
    /// peach = something was written but the day was not closed.
    private func entryMarks(_ env: RitmusEnvironment) -> [String: MTInk] {
        guard let noon = NaploCatchUpModel.noon(env.today, calendar: env.calendar) else { return [:] }
        var out: [String: MTInk] = [:]
        for back in 0..<90 {
            guard let d = env.calendar.date(byAdding: .day, value: -back, to: noon) else { continue }
            let key = MentaDay.key(d, env.calendar)
            let ledger = env.ledger.ledger(for: key)
            if NaploWeek.hasEntry(ledger) { out[key] = ledger.close != nil ? .leaf : .peach }
        }
        return out
    }

    /// „Melyik nap” starts on the shown day when it is a recent past day (the old „Hozzáírás” started on now).
    private func journalStart(_ env: RitmusEnvironment) -> WhenChoice {
        guard let d = selected, let noon = NaploCatchUpModel.noon(d, calendar: env.calendar) else { return .now }
        let now = BoopClock.now()
        guard noon >= whenEarliest(now: now, calendar: .current) else { return .now }
        if let y = Calendar.current.date(byAdding: .day, value: -1, to: now), Calendar.current.isDate(noon, inSameDayAs: y) {
            return .yesterday
        }
        return .other(noon)
    }

    // MARK: states

    @ViewBuilder private var loading: some View {
        VStack(spacing: MT.s3) {
            MTSkeletonSlab(lines: 2, tall: true)
            MTSkeletonSlab(lines: 3)
            MTSkeletonSlab(lines: 3)
        }
        .mtMargin()
        .accessibilityLabel("Töltöm a naplódat")
        if let aHeted { hetedRow(aHeted).mtMargin() }
    }

    // MARK: content

    @ViewBuilder private func content(_ env: RitmusEnvironment) -> some View {
        let d = shown(env)
        let isToday = d == env.today
        let ledger = env.ledger.ledger(for: d)
        let brief = isToday ? morning?.brief : pastBrief
        let moments = DayFour.build(date: d, today: env.today, checkIns: ledger.checkIns, closed: ledger.close != nil,
                                    now: BoopClock.now(), calendar: env.calendar)
        let done = moments.filter { if case .done = $0.state { true } else { false } }.count
        let averages = NaploDayAverages.build(
            day: ledger.checkIns,
            previous: NaploDayAverages.previousDays(d).map { env.ledger.ledger(for: $0).checkIns })

        hero(moments: moments, done: done, isToday: isToday, d: d).mtMargin().mtAppear(0)
        tiles(averages: averages, done: done).mtMargin().mtAppear(1)

        if !isToday, let review = dayReviews?.review(for: d) { reviewNote(review).mtMargin().mtAppear(2) }

        fourSlab(env, d: d, moments: moments, ledger: ledger).mtMargin().mtAppear(3)
        if !averages.isEmpty { averagesSlab(averages).mtMargin().mtAppear(4) }
        journalSlab(env, ledger: ledger, isToday: isToday).mtMargin().mtAppear(5)
        marksSlab(env, d: d, isToday: isToday).mtMargin().mtAppear(6)
        autoSlab(env, d: d, brief: brief?.date == d ? brief : nil).mtMargin().mtAppear(7)
        weekSlab(env).mtMargin().mtAppear(8)
        if let aHeted { hetedRow(aHeted).mtMargin().mtAppear(9) }
    }

    // MARK: hero

    private func adjective(_ slot: String) -> String {
        switch slot { case "06:30": "a reggeli bejelentkezés"; case "10:00": "a déli bejelentkezés"
        case "14:00": "a délutáni bejelentkezés"; default: "az esti lezárás" }
    }

    @ViewBuilder private func hero(moments: [DayFour.Moment], done: Int, isToday: Bool, d: String) -> some View {
        let open = moments.first { $0.state == .now }
        let next = moments.first { if case .upcoming = $0.state { true } else { false } }
        if let open {
            MTHero(lead: "\(done) / 4 kész,", title: "\(adjective(open.slot)) most nyitva.",
                   object: open.slot == "20:00" ? "candle" : "notebook") {
                HStack(spacing: MT.s3) {
                    MTPill(title: open.slot == "20:00" ? "Lezárom a napot" : "Most kitöltöm · \(open.title)") {
                        openPick(.cover(open.slot == "20:00" ? .este : .checkin))
                    }
                    MTIconPill(symbol: "square.and.pencil", label: "Írok egy sort", kind: .quiet) { journalOpen = true }
                }
            }
        } else if isToday {
            MTHero(lead: done == 4 ? "Mind a négy megvan," : "\(done) / 4 kész,",
                   title: done == 4 ? "szépen vitted a napot."
                       : next.map { "a következő: \($0.title), \(opensText($0))." } ?? "a nap további része szabad.",
                   object: "notebook") {
                HStack(spacing: MT.s3) {
                    MTPill(title: "Új bejelentkezés", symbol: "plus") { openPick(.cover(.checkin)) }
                    MTIconPill(symbol: "square.and.pencil", label: "Írok egy sort", kind: .quiet) { journalOpen = true }
                }
            }
        } else {
            MTHero(lead: "\(done) / 4 bejelentkezés", title: "volt ezen a napon.", object: "notebook") {
                MTIconPill(symbol: "square.and.pencil", label: "Hozzáírok egy sort", kind: .primary) { journalOpen = true }
            }
        }
    }

    private func opensText(_ m: DayFour.Moment) -> String {
        if case .upcoming(let at) = m.state { return at.isEmpty ? "" : at }
        return ""
    }

    private func tiles(averages: [NaploDayAverage], done: Int) -> some View {
        let energy = averages.first { $0.id == "energy" }
        let stress = averages.first { $0.id == "stress" }
        return MTTileRow(alignment: .center) {
            MTMetricTile(label: "Bejelentkezés", value: "\(done)", unit: "/ 4", object: "clock", ink: .leaf) {
                fourDots(done: done)
            }
            MTMetricTile(label: "Energia", value: energy?.day.map(naploOneDecimal), unit: "/ 10", object: "heart", ink: .peach) {
                deltaChip(energy)
            }
            MTMetricTile(label: "Feszültség", value: stress?.day.map(naploOneDecimal), unit: "/ 10", object: "thermometer", ink: .sky) {
                deltaChip(stress)
            }
        }
    }

    @ViewBuilder private func deltaChip(_ a: NaploDayAverage?) -> some View {
        if let a, let d = delta(a) {
            MTChip(text: d.way == .flat ? "0" : d.text, ink: d.ink, symbol: d.way == .flat ? "equal" : d.symbol)
                .accessibilityLabel(d.way == .flat ? "a szokott" : d.text)
        }
        else { MTGauge(value: nil, a11y: "nincs adat") }
    }

    /// The four check-ins as four segments (filled = done); „4 hátra” / „mind kész” live in the VoiceOver value.
    private func fourDots(done: Int) -> some View {
        HStack(spacing: 3) {
            ForEach(0..<4, id: \.self) { i in
                Capsule().fill(i < done ? MT.leaf : MT.track).frame(height: 8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bejelentkezések")
        .accessibilityValue(done >= 4 ? "mind a négy kész" : "\(done) a négyből kész, \(4 - done) hátra")
    }

    /// The day against the week before it; nil when either side is missing (never a made-up zero).
    private func delta(_ a: NaploDayAverage) -> MTDelta? {
        guard let day = a.day, let week = a.week else { return nil }
        let diff = day - week
        if abs(diff) < 0.3 { return MTDelta(text: "a szokott", way: .flat, ink: .neutral) }
        let good = a.higherIsWorse ? diff <= 0 : diff >= 0
        return MTDelta(text: (diff > 0 ? "+" : "−") + naploOneDecimal(abs(diff)), way: diff > 0 ? .up : .down,
                       ink: good ? .leaf : .berry)
    }

    private func reviewNote(_ r: DayReview) -> some View {
        VStack(alignment: .leading, spacing: MT.s3) {
            MTAtlasNote(eyebrow: "ATLAS A NAPRÓL", text: r.good, detail: r.next.map { "Másnapra: \($0)" })
            if !r.chips.isEmpty {
                HStack(spacing: MT.s2) {
                    ForEach(r.chips, id: \.self) { c in
                        MTChip(text: c.label, ink: c.tone == .good ? .leaf : (c.tone == .watch ? .sun : .neutral))
                    }
                }
            }
        }
    }

    // MARK: the four check-ins

    private func slotObject(_ slot: String) -> String {
        switch slot { case "06:30": "coffee"; case "10:00": "clock"; case "14:00": "book"; default: "candle" }
    }

    private func fourSlab(_ env: RitmusEnvironment, d: String, moments: [DayFour.Moment], ledger: DayLedger) -> some View {
        VStack(alignment: .leading, spacing: MT.s2) {
            Text("A nap négy bejelentkezése").font(MT.head).foregroundStyle(MT.ink)
            ForEach(Array(moments.enumerated()), id: \.element.id) { i, m in
                if i > 0 { MTRule() }
                momentRow(env, d: d, m: m, ledger: ledger)
            }
        }
        .padding(MT.s5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mtMilk()
    }

    @ViewBuilder private func momentRow(_ env: RitmusEnvironment, d: String, m: DayFour.Moment, ledger: DayLedger) -> some View {
        switch m.state {
        case .done(let time, let energy):
            let isOpen = openSlot == m.slot
            MTRow(object: slotObject(m.slot), title: m.title,
                  line: ["\(naploTime(time, calendar: env.calendar))", energy.map { "energia \($0)" }]
                    .compactMap { $0 }.joined(separator: " · "),
                  action: { withAnimation(MTMotion.component) { openSlot = isOpen ? nil : m.slot } }) {
                HStack(spacing: MT.s2) {
                    MTStateMark(state: .done, label: "kész")
                    Image(systemName: "chevron.down").font(.system(size: 12, weight: .bold)).foregroundStyle(MT.ink3)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                }
            }
            .accessibilityValue(isOpen ? "nyitva" : "zárva")
            if isOpen, let c = ledger.checkIns.filter({ $0.slot == m.slot }).max(by: { $0.capturedAt < $1.capturedAt }) {
                checkInDetail(env, d: d, c: c)
            }
        case .now:
            MTRow(object: slotObject(m.slot), title: m.title) {
                MTCoin(symbol: m.slot == "20:00" ? "moon.stars.fill" : "play.fill",
                       label: (m.slot == "20:00" ? "Lezárom" : "Kitöltöm") + " · most nyitva") {
                    openPick(.cover(m.slot == "20:00" ? .este : .checkin))
                }
            }
        case .missed(let catchUp):
            MTRow(object: slotObject(m.slot), title: m.title) {
                HStack(spacing: MT.s2) {
                    MTStateMark(state: .missed, label: "kimaradt")
                    if catchUp {
                        MTCoin(symbol: "arrow.uturn.backward", label: "Pótlom") {
                            catchUpCover = NaploFourCover(date: d, slot: m.slot)
                        }
                    }
                }
            }
        case .upcoming(let at):
            MTRow(object: slotObject(m.slot), title: m.title, line: at.isEmpty ? "ébredés után" : at) {
                MTStateMark(state: .waiting, label: "később")
            }
            .opacity(0.8)
        }
    }

    /// What was answered at that moment (the old `VKCheckInDetail`, in the Menta voice).
    private func checkInDetail(_ env: RitmusEnvironment, d: String, c: LedgerCheckIn) -> some View {
        let answers = CheckinDone.answers(c)
        let f = CheckinDone.figures(c)
        let figures = [f.hr.map { "pulzus \($0)" }, f.hrv.map { "HRV \(naploOneDecimal($0))" }, f.steps.map { "lépés \($0)" },
                       f.sleepMinutes.map { "alvás \(sleepHoursText(Double($0) / 60))" }].compactMap { $0 }
        return VStack(alignment: .leading, spacing: MT.s3) {
            if env.showsPending(c, date: d) {
                MTChip(text: "még a telefonon", ink: .sun, symbol: "icloud.slash")
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: MT.s3), GridItem(.flexible(), spacing: MT.s3)],
                      alignment: .leading, spacing: MT.s3) {
                ForEach(Array(answers.enumerated()), id: \.offset) { _, a in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(a.label).font(MT.caption).foregroundStyle(MT.ink3)
                        Text(a.value ?? "–").font(MT.num).foregroundStyle(a.value == nil ? MT.ink3 : MT.ink)
                        if let detail = a.detail { Text(detail).font(MT.caption).foregroundStyle(MT.ink2) }
                    }
                    .accessibilityElement(children: .combine)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if let note = c.note, !note.isEmpty {
                Text(note).font(MT.body).foregroundStyle(MT.ink2).fixedSize(horizontal: false, vertical: true)
            }
            if !figures.isEmpty {
                Text(figures.joined(separator: " · ")).font(MT.caption).foregroundStyle(MT.ink3)
            }
        }
        .padding(MT.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MT.milkStrong, in: .rect(cornerRadius: MT.rTile, style: .continuous))
        .transition(.opacity)
    }

    // MARK: the day against the person's own average

    private func averagesSlab(_ items: [NaploDayAverage]) -> some View {
        VStack(alignment: .leading, spacing: MT.s4) {
            Text("A napod átlaga").font(MT.head).foregroundStyle(MT.ink)
                .accessibilityHint("Az áthúzott szám a megelőző hét átlaga")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: MT.s4), GridItem(.flexible(), spacing: MT.s4)],
                      alignment: .leading, spacing: MT.s4) {
                ForEach(items) { a in
                    VStack(alignment: .leading, spacing: MT.s1) {
                        Text(a.title).font(MT.label).foregroundStyle(MT.ink2)
                        MTPriceTag(value: a.day.map(naploOneDecimal), unit: "/ 10", was: a.week.map(naploOneDecimal),
                                   delta: delta(a), small: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            MTFold(title: "Napszakonként") {
                VStack(alignment: .leading, spacing: MT.s4) {
                    ForEach(items) { a in
                        VStack(alignment: .leading, spacing: MT.s2) {
                            Text(a.title).font(MT.label).foregroundStyle(MT.ink2)
                            MTColumns(columns: zip(["R", "D", "Du", "E"], a.moments).enumerated().map { i, pair in
                                MTColumns.Column(id: "\(a.id)\(i)", label: pair.0, fraction: pair.1.map { Double($0) / 10 },
                                                 ink: a.higherIsWorse ? .peach : .leaf,
                                                 spoken: "\(["Reggel", "Délben", "Délután", "Este"][i]): " + (pair.1.map { "\($0) a tízből" } ?? "nincs adat"))
                            }, height: 56)
                        }
                    }
                }
            }
            .padding(.horizontal, -MT.s5)
        }
        .padding(MT.s5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mtMilk()
    }

    // MARK: the journal

    private func journalSlab(_ env: RitmusEnvironment, ledger: DayLedger, isToday: Bool) -> some View {
        let lines = ledger.journal
            .filter { !($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .sorted { $0.capturedAt > $1.capturedAt }
        return VStack(alignment: .leading, spacing: MT.s3) {
            HStack(spacing: MT.s3) {
                MTObject(name: "notebook", size: 40, grounded: false)
                Text(isToday ? "Mai bejegyzések" : "Bejegyzések").font(MT.head).foregroundStyle(MT.ink)
            }
            if let journalNote { MTChip(text: journalNote, ink: .leaf, symbol: "checkmark").transition(.opacity) }
            if lines.isEmpty {
                Text("Erre a napra nincs napló-sor.").font(MT.body).foregroundStyle(MT.ink2)
            } else {
                ForEach(Array(lines.enumerated()), id: \.element.id) { i, line in
                    if i > 0 { MTRule() }
                    HStack(alignment: .firstTextBaseline, spacing: MT.s3) {
                        Text(naploTime(line.capturedAt, calendar: env.calendar)).font(MT.label).foregroundStyle(MT.ink3)
                            .monospacedDigit().frame(width: 44, alignment: .leading)
                        Text(line.text ?? "").font(MT.body).foregroundStyle(MT.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        if line.pending {
                            Image(systemName: "icloud.slash").font(.system(size: 13, weight: .semibold)).foregroundStyle(MT.sunText)
                                .accessibilityLabel("Még nincs elküldve")
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            MTPill(title: isToday ? "Írok egy sort" : "Hozzáírok egy sort", kind: .soft, symbol: "square.and.pencil") {
                journalOpen = true
            }
        }
        .padding(MT.s5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mtMilk()
    }

    // MARK: marks, water, quick doors

    private func marksSlab(_ env: RitmusEnvironment, d: String, isToday: Bool) -> some View {
        let _ = env.marksTick   // redraw on every tap and server read
        let counts = env.dayMarks.counts(day: d)
        let water = etel.day.map { (ml: Int($0.consumed.water.rounded()), target: Int($0.targets.water.rounded())) }
        let canWrite = NaploPage.markWritable(d, today: env.today)
        let waterLine = water.map { w in w.target > 0 ? "\(naploWater(w.ml)) / \(naploWater(w.target))" : naploWater(w.ml) }
            ?? (etel.dayProblem != nil ? "most nem elérhető" : "–")
        return VStack(alignment: .leading, spacing: MT.s2) {
            Text("Jelölők és víz").font(MT.head).foregroundStyle(MT.ink)
            MTRow(object: "glass", title: "Víz", line: waterLine) {
                if water != nil {
                    MTCoin(symbol: "plus", label: "Két deci víz hozzáadása") { Task { markNote = await etel.addWater(200) } }
                }
            }
            MTRule()
            markRow(env, .caffeine, object: "coffee", title: "Koffein", unit: "csésze", one: "Egy csésze",
                    d: d, count: counts[.caffeine], canWrite: canWrite)
            MTRule()
            markRow(env, .alcohol, object: "wine", title: "Alkohol", unit: "ital", one: "Egy ital",
                    d: d, count: counts[.alcohol], canWrite: canWrite)
            if !canWrite {
                Text("A jelölőket csak az elmúlt 7 napra lehet átírni.").font(MT.caption).foregroundStyle(MT.ink3)
            }
            if let markNote {
                Text(markNote).font(MT.caption).foregroundStyle(MT.ink2)
                    .accessibilityAddTraits(.updatesFrequently)
            }
            if isToday {
                MTRule()
                MTRow(object: "pills", title: "Kiegészítők") { openPick(.quick(.supplements)) }
            }
            MTRule()
            MTRow(object: "sneakers", title: "Sport rögzítése") { openPick(.quick(.sport)) }
        }
        .padding(MT.s5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mtMilk()
    }

    private func markRow(_ env: RitmusEnvironment, _ kind: DayMarkKind, object: String, title: String, unit: String,
                         one: String, d: String, count: Int?, canWrite: Bool) -> some View {
        MTRow(object: object, title: title, line: count.map { "\($0) \(unit)" } ?? "– \(unit)") {
            if canWrite {
                MTStepper(text: count.map(String.init) ?? "–", label: title,
                          canDown: (count ?? 0) > 0, canUp: (count ?? 0) < DayMarkerPayload.maxCount,
                          onDown: { Task { await mark(env, kind, delta: -1, day: d) } },
                          onUp: { Task { await mark(env, kind, delta: 1, day: d) } })
            }
        }
    }

    private func mark(_ env: RitmusEnvironment, _ kind: DayMarkKind, delta: Int, day: String) async {
        do {
            try await env.stepDayMark(kind, by: delta, day: day)
            markNote = nil
        } catch {
            markNote = "Most nem sikerült elmenteni — próbáld újra."
        }
    }

    // MARK: automatic numbers

    private func numbers(_ env: RitmusEnvironment, d: String, brief: Brief?) -> NaploNumbers {
        let history = NaploDays.days(from: NaploDays.range(endingOn: d).from, to: d)
            .filter { $0 != d }
            .compactMap { NaploNumbers.latestStress(env.ledger.ledger(for: $0).checkIns) }
        return NaploNumbers(kaja: kaja?.score,
                            stressToday: NaploNumbers.latestStress(env.ledger.ledger(for: d).checkIns),
                            stressHistory: history,
                            gymMinutes: NaploNumbers.gymMinutes(brief?.day.session),
                            sportMinutes: NaploNumbers.sportMinutes(brief?.day.sport ?? []),
                            steps: brief?.day.steps, stepsGoal: brief?.day.stepsGoal ?? 8000)
    }

    private func autoSlab(_ env: RitmusEnvironment, d: String, brief: Brief?) -> some View {
        let n = numbers(env, d: d, brief: brief)
        let stressWord: String? = n.stress.flatMap { s in
            switch s.tone {
            case .worse: "magasabb a szokottnál"
            case .better: "alacsonyabb a szokottnál"
            case .neutral: s.baseline == nil ? nil : "a szokott szinten"
            }
        }
        let stressInk: Color = switch n.stress?.tone { case .worse: MT.berryText; case .better: MT.leafText; default: MT.ink }
        let kajaValue = n.kaja.map { "\($0) / 100" }
            ?? (kaja?.locked == true ? "még zárva" : (etel.day != nil || etel.dayProblem != nil ? "nincs pontszám" : "–"))
        return VStack(alignment: .leading, spacing: MT.s4) {
            Text("A telefon és az óra szerint").font(MT.head).foregroundStyle(MT.ink)
            MTBar(label: "Lépés",
                  value: n.steps.map { "\(naploGrouped($0)) / \(naploGrouped(n.stepsGoal))" } ?? "–",
                  fraction: n.steps.map { Double($0) / Double(max(n.stepsGoal, 1)) }, ink: .leaf)
            MTBar(label: "Kaja-pontszám", value: kajaValue, fraction: n.kaja.map { Double($0) / 100 }, ink: .peach)
            MTRule()
            MTRow(object: "dumbbell", title: "Edzés",
                  line: n.edzes.map { "\($0) perc" } ?? (brief?.day.session.map { _ in "tervezett" } ?? "0 perc")) { onTab(.edzes) }
            MTRule()
            MTRow(object: "stopwatch", title: "Kardió", line: "\(n.kardio ?? 0) perc") { Color.clear.frame(width: 1, height: 1) }
            MTRule()
            MTRow(object: "thermometer", title: "Stressz") {
                Text(n.stress.map { "\($0.value) / 10" } ?? "–").font(MT.num).foregroundStyle(stressInk).monospacedDigit()
                    .accessibilityLabel(n.stress.map { "\($0.value) a tízből" + (stressWord.map { ", " + $0 } ?? "") } ?? "nincs bejelentkezés")
            }
        }
        .padding(MT.s5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mtMilk()
    }

    // MARK: the week

    private func weekSlab(_ env: RitmusEnvironment) -> some View {
        let letters = NaploWeek.letters
        let cols: [MTColumns.Column] = day.week.enumerated().map { i, date in
            let key = MentaDay.key(date, env.calendar)
            let count = env.ledger.ledger(for: key).checkIns.count
            let future = key > env.today
            return MTColumns.Column(
                id: key, label: letters[min(i, 6)], fraction: (future || count == 0) ? nil : min(1, Double(count) / 4),
                on: key == shown(env), ink: .leaf,
                spoken: "\(letters[min(i, 6)]): " + (future ? "még nem jött el" : (count == 0 ? "nincs bejelentkezés" : "\(count) bejelentkezés")))
        }
        return VStack(alignment: .leading, spacing: MT.s3) {
            Text("A hét").font(MT.head).foregroundStyle(MT.ink)
                .accessibilityHint("Hány bejelentkezés volt naponta")
            MTColumns(columns: cols, height: 72) { key in
                withAnimation(MTMotion.component) { day.pick(key: key) }
            }
        }
        .padding(MT.s5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mtMilk()
    }

    // MARK: A heted

    private func hetedRow(_ store: AHetedStore) -> some View {
        let has = ahHasHeti(store, testadatok)
        let steps = store.steps(hasHeti: has)
        let doneSteps = store.done(hasHeti: has)
        return VStack(alignment: .leading, spacing: 0) {
            MTRow(object: "calendar", title: "A heted · " + store.range,
                  line: store.current?.memoir?.title,
                  action: onHeted) {
                HStack(spacing: MT.s2) {
                    if steps > 0 {
                        MTRing(progress: store.isDone ? 1 : Double(doneSteps) / Double(steps), ink: .plum, width: 5) {
                            Text(store.isDone ? "kész" : "\(doneSteps)/\(steps)").font(MT.text(10, .bold, relativeTo: .caption2))
                                .foregroundStyle(MT.ink)
                        }
                        .frame(width: 44, height: 44)
                    }
                    MTChevron()
                }
            }
            .accessibilityHint("Megnyitja a heted")
        }
        .padding(.horizontal, MT.s5).padding(.vertical, MT.s2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mtMilk()
    }
}
