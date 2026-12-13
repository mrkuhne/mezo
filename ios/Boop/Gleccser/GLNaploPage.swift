import SwiftUI
import BoopCore
import BoopDesign

/// **Napló** in the Gleccser look (mezo-r36n9.430): how am I, and what happened. The same data, writes and routes
/// as `NaploPage` — the composition is new. Glance: the day's four check-ins as four lenses with the one action
/// that is open now. Explore: the day's averages, the week, what I log by hand, the journal, what the phone
/// measured. Deep: a done check-in's answers under the lenses, the check-in and evening covers, the quick sheets.
struct GLNaploPage: View {
    let onTab: (VKTab) -> Void
    var onHeted: () -> Void = {}

    @Environment(GLDay.self) private var glDay: GLDay?
    @Environment(AHetedStore.self) private var aHeted: AHetedStore?
    @Environment(RitmusEnvironment.self) private var env: RitmusEnvironment?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(DayReviewStore.self) private var dayReviews: DayReviewStore?
    @Environment(\.foodClient) private var food
    @Environment(\.openPick) private var openPick
    @Environment(\.openAccount) private var openAccount
    @Environment(\.scenePhase) private var scenePhase
    @State private var etel = EtelStore()
    @State private var kaja: KajaDay?
    @State private var selected: String?
    @State private var pastBrief: Brief?
    @State private var markNote: String?
    @State private var draft = ""
    @State private var saving = false
    @State private var journalProblem: String?
    @FocusState private var typing: Bool
    @State private var calendarOpen = false
    @State private var catchUpCover: NaploFourCover?

    private var shown: String { selected ?? env?.today ?? GLDay.today() }

    var body: some View {
        GLScaffold(page: "Napló", shortDate: GLDates.short(shown), tint: .naplo,
                   onCalendar: env == nil ? nil : { calendarOpen = true }, onRefresh: { @MainActor in await refresh() }) {
            GLHeader(page: "Napló", dateLine: GLDates.headLine(shown), tint: .naplo, object: .feather,
                     backToToday: selected == nil ? nil : { choose(env?.today ?? GLDay.today()) }) {
                GLIconButton("calendar", label: "Naptár") { calendarOpen = true }.disabled(env == nil)
                GLIconButton("person.crop.circle", label: "Fiók") { openAccount() }
            }
            if let env {
                GLCore(days: weekDays(env), tint: .naplo, onPick: { choose($0) },
                       onWeek: { choose(NaploWeek.shift(day(env), weeks: $0, today: env.today)) })
                content(env)
            } else {
                GLSkeletonPage(label: "Töltöm a naplódat")
                hetedRow
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .task(id: env.map(ObjectIdentifier.init)) {
            #if DEBUG
            if let day = UserDefaults.standard.string(forKey: "naploDay"), env != nil { choose(day) }
            #endif
            await refresh()
        }
        .task(id: "\(selected ?? "")|\(env != nil)|\(dayReviews != nil)") {
            if let env, let d = selected, d != env.today { await dayReviews?.load(d) }
        }
        .onChange(of: scenePhase) { _, p in if p == .active { Task { await refresh() } } }
        .onChange(of: env?.mealDraftsTick) { Task { await loadFood() } }
        .onChange(of: glDay?.ymd, initial: true) { _, _ in adopt() }
        .onChange(of: env != nil) { _, _ in adopt() }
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
        .sheet(isPresented: $calendarOpen) {
            if let env {
                let d = day(env)
                VKCalendarSheet(selected: NaploCatchUpModel.noon(d, calendar: env.calendar) ?? BoopClock.now(), hue: .glacier,
                                marks: NaploPage.entryMarks(env), latest: BoopClock.now()) { picked in
                    calendarOpen = false
                    choose(NaploPage.ymd(picked, calendar: env.calendar))
                }
                .vkSheetStyle()
            }
        }
        #if DEBUG
        .task(id: env != nil) { if env != nil, UserDefaults.standard.bool(forKey: "naploCalendar") { calendarOpen = true } }
        #endif
        .toolbar {
            // the keyboard's own bar covers the journal's buttons while typing: the save lives here too
            ToolbarItemGroup(placement: .keyboard) {
                if typing, let env {
                    Button("Mentés") { Task { await saveJournal(env) } }
                        .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || saving)
                }
                Spacer()
                Button("Kész") { typing = false }
            }
        }
    }

    // MARK: - The day

    private func day(_ env: RitmusEnvironment) -> String { selected ?? env.today }

    /// A day picked here becomes the shell's day; `adopt` then shows it.
    private func choose(_ day: String) {
        if let glDay { glDay.pick(day); adopt() } else { pick(day) }
    }

    /// The shell's day as this page shows it: the journal has no future.
    private func adopt() {
        guard let env, let glDay else { return }
        pick(min(glDay.shown, env.today))
    }

    private func pick(_ day: String) {
        guard let env else { return }
        let next: String? = day == env.today ? nil : day
        guard next != selected else { return }
        selected = next
        pastBrief = nil
        markNote = nil
        kaja = nil   // never the previous day's score under the new date
        Task { await loadFood(); await loadPastBrief() }
    }

    private func refresh() async {
        async let food: Void = loadFood()
        async let naplo: Void = env?.refreshNaplo() ?? ()
        async let marks: Void = env?.refreshDayMarks() ?? ()
        async let past: Void = loadPastBrief()
        _ = await (food, naplo, marks, past)
    }

    private func loadFood() async {
        guard let food, let env else { return }
        let d = day(env)
        let when = d == env.today ? BoopClock.now() : (NaploCatchUpModel.noon(d, calendar: env.calendar) ?? BoopClock.now())
        async let k = try? food.kajaDay(on: when, week: false)
        await etel.loadDay(food: food, now: when)
        let result = await k
        if day(env) == d { kaja = result }
    }

    private func loadPastBrief() async {
        guard let env, let morning, let d = selected, d != env.today else { return }
        let b = try? await morning.brief(for: d)
        if selected == d { pastBrief = b }
    }

    /// The week core: a day's band is how many of its four check-ins are done; a bead marks any entry at all.
    private func weekDays(_ env: RitmusEnvironment) -> [GLCoreDay] {
        let now = BoopClock.now()
        func ledger(_ d: String) -> DayLedger { env.ledger.ledger(for: d) }
        func done(_ d: String) -> Int {
            let l = ledger(d)
            return DayFour.build(date: d, today: env.today, checkIns: l.checkIns, closed: l.close != nil, now: now, calendar: env.calendar)
                .filter { if case .done = $0.state { true } else { false } }.count
        }
        func level(_ d: String) -> Double? {
            guard d <= env.today else { return nil }
            let n = done(d)
            return n == 0 ? nil : Double(n) / 4
        }
        return GLDates.week(selected: day(env), lockFuture: true, level: level,
                            dot: { d in d <= env.today && NaploWeek.hasEntry(ledger(d)) },
                            note: { d in d > env.today ? nil : (NaploWeek.hasEntry(ledger(d)) ? "\(done(d)) bejelentkezés a négyből" : "nincs bejegyzés") })
    }

    // MARK: - Sections

    @ViewBuilder private var hetedRow: some View {
        if let aHeted { AHetedNaploRow(store: aHeted, onOpen: onHeted).id("heted") }
    }

    @ViewBuilder private func content(_ env: RitmusEnvironment) -> some View {
        let d = day(env)
        let isToday = d == env.today
        let ledger = env.ledger.ledger(for: d)
        let brief = isToday ? morning?.brief : pastBrief
        GLNaploFour(
            moments: DayFour.build(date: d, today: env.today, checkIns: ledger.checkIns, closed: ledger.close != nil,
                                   now: BoopClock.now(), calendar: env.calendar),
            calendar: env.calendar, checkIns: ledger.checkIns, isToday: isToday,
            detail: { c in
                AnyView(VKCheckInDetail(heading: "\(CheckinDone.slotName(c.slot).uppercased()) · \(CheckinFlow.clock(c.capturedAt, env.calendar))",
                                        pending: env.showsPending(c, date: d), answers: CheckinDone.answers(c), note: c.note,
                                        snapshot: CheckinDone.figures(c)))
            },
            onNow: { slot in openPick(.cover(slot == "20:00" ? .este : .checkin)) },
            onCatchUp: { slot in catchUpCover = NaploFourCover(date: d, slot: slot) },
            onNew: isToday ? { openPick(.cover(.checkin)) } : nil)
            .id("glance")
        // Atlas about a past day, when there is a review of it
        if !isToday, let review = dayReviews?.review(for: d) {
            NapErtekelesCard(review: review).glReveal(0)
        }
        NaploAverageCarousel(items: NaploDayAverages.build(
            day: ledger.checkIns,
            previous: NaploDayAverages.previousDays(d).map { env.ledger.ledger(for: $0).checkIns }))
            .padding(.horizontal, -GL.margin)
        hetedRow

        VStack(alignment: .leading, spacing: GL.s3) {
            GLSection(isToday ? "Kézi rögzítés" : "Kézi rögzítés · ezen a napon")
            manualRows(env, day: d, isToday: isToday)
        }
        .id("manual")

        VStack(alignment: .leading, spacing: GL.s3) {
            GLSection(isToday ? "Mai bejegyzések" : "Bejegyzések")
            NaploJournalCard(lines: ledger.journal, calendar: env.calendar, draft: $draft, typing: $typing,
                             saving: saving, problem: journalProblem,
                             onSave: { Task { await saveJournal(env) } }, onLonger: { openPick(.quick(.journal)) },
                             isToday: isToday)
        }
        .id("journal")

        VStack(alignment: .leading, spacing: GL.s3) {
            GLSection("Automatikus")
            autoRows(env, day: d, brief: brief?.date == d ? brief : nil)
        }
        .id("auto")
    }

    // What I log by hand: water, coffee, drinks, supplements, sport — one pane, one line each.
    @ViewBuilder private func manualRows(_ env: RitmusEnvironment, day d: String, isToday: Bool) -> some View {
        let _ = env.marksTick   // redraw on every tap and server read
        let counts = env.dayMarks.counts(day: d)
        let water = etel.day.map { (ml: Int($0.consumed.water.rounded()), target: Int($0.targets.water.rounded())) }
        let canWrite = NaploPage.markWritable(d, today: env.today)
        VStack(spacing: 0) {
            GLRow("drop.fill", title: "Víz",
                  note: water.map { w in w.target > 0 ? "\(naploWater(w.ml)) / \(naploWater(w.target))" : naploWater(w.ml) }
                    ?? (etel.dayProblem != nil ? "most nem elérhető" : "–"), tint: GL.fat) {
                if water != nil {
                    Button { Task { markNote = await etel.addWater(200) } } label: {
                        Text("+2 dl").font(GLType.caption).foregroundStyle(GL.azure)
                            .padding(.horizontal, 14).frame(minHeight: 36)
                            .background(Capsule().fill(GL.azure.opacity(0.13)))
                            .frame(minHeight: 44).contentShape(.rect)
                    }
                    .buttonStyle(GLPressStyle())
                    .accessibilityLabel("Két deci víz hozzáadása")
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(water.map { "Víz: \(naploWater($0.ml))" + ($0.target > 0 ? ", a cél \(naploWater($0.target))" : "") } ?? "Víz: nincs adat")
            GLDivider()
            markRow(env, .caffeine, day: d, count: counts[.caffeine], canWrite: canWrite)
            GLDivider()
            markRow(env, .alcohol, day: d, count: counts[.alcohol], canWrite: canWrite)
            if isToday {
                GLDivider()
                Button { openPick(.quick(.supplements)) } label: {
                    GLRow("pills.fill", title: "Kiegészítők", note: "mai adagok", tint: GLTint.etel.strong, arrow: true)
                }
                .buttonStyle(GLPressStyle())
                .accessibilityLabel("Kiegészítők. Megnyitja a mai adagokat.")
            }
            GLDivider()
            Button { openPick(.quick(.sport)) } label: {
                GLRow("figure.run", title: "Sport rögzítése", tint: GLTint.edzes.strong, arrow: true)
            }
            .buttonStyle(GLPressStyle())
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
        .glFrost()
        if let markNote {
            Text(markNote).font(GLType.caption).foregroundStyle(GL.ink3)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
                .accessibilityAddTraits(.updatesFrequently)
        }
    }

    private func markRow(_ env: RitmusEnvironment, _ kind: DayMarkKind, day d: String, count: Int?, canWrite: Bool) -> some View {
        let (icon, tint, title, unit, one): (String, Color, String, String, String) = switch kind {
        case .caffeine: ("cup.and.heat.waves.fill", GL.amberText, "Koffein", "csésze", "Egy csésze")
        case .alcohol: ("wineglass.fill", GL.protein, "Alkohol", "ital", "Egy ital")
        }
        let c = count ?? 0
        return GLRow(icon, title: title, note: count.map { "\($0) \(unit)" } ?? "– \(unit)", tint: tint) {
            if canWrite {
                GLStepper(minus: c > 0 ? { Task { await mark(env, kind, delta: -1, day: d) } } : nil,
                          plus: { Task { await mark(env, kind, delta: 1, day: d) } },
                          minusLabel: "\(one) levonása", plusLabel: "\(one) hozzáadása")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(title): \(c) \(unit)")
    }

    // What the phone and the app measured: steps, training, cardio, stress, the food score.
    @ViewBuilder private func autoRows(_ env: RitmusEnvironment, day d: String, brief: Brief?) -> some View {
        let n = numbers(env, day: d, brief: brief)
        let loading = brief == nil
        VStack(spacing: 0) {
            GLRow("figure.walk", title: "Lépés",
                  note: n.steps.map { "\(naploGrouped($0)) / \(naploGrouped(n.stepsGoal))" } ?? (loading ? "–" : "nincs adat"),
                  tint: GLTint.edzes.strong) {
                if let s = n.steps { miniLens(Double(s) / Double(max(n.stepsGoal, 1)), .edzes) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(n.steps.map { "Lépés: \($0), a cél \(n.stepsGoal)" } ?? "Lépés: nincs adat")
            GLDivider()
            Button { onTab(.edzes) } label: {
                GLRow("dumbbell.fill", title: "Edzés",
                      note: n.edzes.map { "\($0) perc" } ?? (brief?.day.session.map { _ in "tervezett" } ?? "0 perc"),
                      tint: GLTint.edzes.strong, arrow: true)
            }
            .buttonStyle(GLPressStyle())
            .accessibilityLabel("Edzés: " + (n.edzes.map { "\($0) perc" } ?? "nincs kész edzés"))
            .accessibilityHint("Megnyitja az Edzés oldalt")
            GLDivider()
            GLRow("heart.fill", title: "Kardió", note: n.kardio.map { "\($0) perc" } ?? "0 perc", tint: GL.protein)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Kardió: \(n.kardio ?? 0) perc")
            GLDivider()
            stressRow(n.stress)
            GLDivider()
            GLRow("fork.knife", title: "Étel-pontszám",
                  note: n.kaja.map { "\($0) / 100" } ?? (kaja?.locked == true ? "még zárva" : (etel.day != nil || etel.dayProblem != nil ? "nincs pontszám" : "–")),
                  tint: GLTint.etel.strong) {
                if let k = n.kaja { miniLens(Double(k) / 100, .etel) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(n.kaja.map { "Étel-pontszám: \($0) a százból" } ?? "Étel-pontszám: nincs még")
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
        .glFrost()
    }

    private func miniLens(_ value: Double, _ tint: GLTint) -> some View {
        GLLens(value: value, text: "", tint: tint, size: 34).accessibilityHidden(true)
    }

    private func stressRow(_ s: NaploNumbers.Stress?) -> some View {
        let word: String? = s.flatMap { s in
            switch s.tone {
            case .worse: "magasabb a szokottnál"
            case .better: "alacsonyabb a szokottnál"
            case .neutral: s.baseline == nil ? nil : "a szokott szinten"
            }
        }
        let kind: GLStatus.Kind = switch s?.tone { case .worse: .watch; case .better: .good; default: .neutral }
        return GLRow("waveform.path.ecg", title: "Stressz", note: s.map { "\($0.value) / 10" } ?? "nincs bejelentkezés", tint: GLTint.naplo.strong) {
            if let word { GLStatus(word, kind: kind) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Stressz: " + (s.map { "\($0.value) a tízből" + (word.map { ", \($0)" } ?? "") } ?? "nincs bejelentkezés"))
    }

    private func mark(_ env: RitmusEnvironment, _ kind: DayMarkKind, delta: Int, day: String) async {
        do {
            try await env.stepDayMark(kind, by: delta, day: day)
            markNote = nil
        } catch {
            markNote = "Most nem sikerült elmenteni — próbáld újra."
        }
    }

    private func saveJournal(_ env: RitmusEnvironment) async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !saving else { return }
        saving = true
        defer { saving = false }
        do {
            try await env.captureJournal(text: text, at: BoopClock.now())
            draft = ""
            journalProblem = nil
            typing = false
        } catch {
            journalProblem = "Most nem sikerült elmenteni — próbáld újra."
        }
    }

    private func numbers(_ env: RitmusEnvironment, day d: String, brief: Brief?) -> NaploNumbers {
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
}

// MARK: - The day's four check-ins as four lenses

struct GLNaploFour: View {
    let moments: [DayFour.Moment]
    let calendar: Calendar
    let checkIns: [LedgerCheckIn]
    let isToday: Bool
    let detail: (LedgerCheckIn) -> AnyView
    let onNow: (String) -> Void
    let onCatchUp: (String) -> Void
    var onNew: (() -> Void)? = nil
    @State private var selected: String?
    @State private var pulse = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduce

    private static let symbols: [String: String] = [
        "06:30": "sunrise.fill", "10:00": "sun.max.fill", "14:00": "sun.haze.fill", "20:00": "moon.stars.fill",
    ]

    private var done: Int { moments.filter { if case .done = $0.state { true } else { false } }.count }
    private var open: DayFour.Moment? { moments.first { $0.state == .now } }

    private var sentence: String {
        if let open { return "A \(open.title.lowercased())i bejelentkezés most nyitva" }
        if done == 4 { return isToday ? "Mind a négy bejelentkezés megvan mára" : "Mind a négy bejelentkezés megvolt" }
        if done == 0 { return isToday ? "Ma még nem jelentkeztél be" : "Ezen a napon nem volt bejelentkezés" }
        return isToday ? "\(done) bejelentkezés megvan a négyből" : "\(done) bejelentkezés volt a négyből"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: GL.s5) {
            VStack(alignment: .leading, spacing: 6) {
                Text("A nap négy bejelentkezése").glLabel()
                Text(sentence).font(GLType.reading).foregroundStyle(GL.ink).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            let columns = typeSize.isAccessibilitySize
                ? [GridItem(.flexible(), alignment: .top), GridItem(.flexible(), alignment: .top)]
                : Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .top), count: 4)
            LazyVGrid(columns: columns, alignment: .center, spacing: 14) {
                ForEach(moments) { moment($0) }
            }

            if let slot = selected, let c = checkIns.filter({ $0.slot == slot }).max(by: { $0.capturedAt < $1.capturedAt }) {
                detail(c).padding(16).frame(maxWidth: .infinity, alignment: .leading).glFrost().transition(.opacity)
            } else if done > 0 {
                Text("Koppints egy kész bejelentkezésre a válaszaidért.").font(GLType.caption).foregroundStyle(GL.ink3)
            }

            if let open {
                GLButton("Most kitöltöm · \(open.title)", arrow: true, wide: true) { onNow(open.slot) }
                    .accessibilityHint("Elindítja a \(open.title.lowercased())i bejelentkezést")
            } else if let onNew {
                GLButton("Új bejelentkezés", symbol: "plus", style: .frost, action: onNew)
            }
        }
        .animation(GLMotion.pick(GLMotion.component, reduce: reduce), value: selected)
        .onAppear { if !reduce { withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { pulse = true } } }
    }

    @ViewBuilder private func moment(_ m: DayFour.Moment) -> some View {
        let isNow = m.state == .now
        let isDone: Bool = { if case .done = m.state { true } else { false } }()
        let size: CGFloat = 68
        VStack(spacing: 8) {
            ZStack {
                switch m.state {
                case .done(_, let energy):
                    GLLens(value: energy.map { Double($0) / 10 } ?? 1, text: energy.map { "\($0)" } ?? "", tint: .naplo, size: size)
                    if energy == nil {
                        Image(systemName: "checkmark").font(.system(size: 20, weight: .bold)).foregroundStyle(GLTint.naplo.strong)
                    }
                case .now:
                    Circle().fill(GL.azure.opacity(pulse ? 0.20 : 0.10)).frame(width: size + 14, height: size + 14)
                    Circle().fill(GL.frostHigh)
                    Circle().strokeBorder(GL.azure, lineWidth: 3)
                    Image(systemName: Self.symbols[m.slot] ?? "sun.max.fill").font(.system(size: 22, weight: .medium))
                        .symbolRenderingMode(.hierarchical).foregroundStyle(GL.azure)
                case .missed:
                    Circle().fill(GL.frostLow)
                    Circle().strokeBorder(GL.ink3.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                    Image(systemName: Self.symbols[m.slot] ?? "sun.max.fill").font(.system(size: 20, weight: .medium))
                        .symbolRenderingMode(.hierarchical).foregroundStyle(GL.ink3)
                case .upcoming:
                    Circle().fill(GL.frostLow)
                    Circle().strokeBorder(GL.hairline, lineWidth: 1.5)
                    Image(systemName: Self.symbols[m.slot] ?? "sun.max.fill").font(.system(size: 20, weight: .medium))
                        .symbolRenderingMode(.hierarchical).foregroundStyle(GL.ink3)
                }
                if selected == m.slot { Circle().strokeBorder(GL.ink.opacity(0.75), lineWidth: 1.5).padding(-5) }
            }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
            Text(m.title).font(GLType.strong).foregroundStyle(GL.ink).lineLimit(1).minimumScaleFactor(0.7)
            switch m.state {
            case .done(let time, let energy):
                Text(naploTime(time, calendar: calendar) + (energy == nil ? "" : "\nenergia"))
                    .font(GLType.text(12.5, .medium, relativeTo: .caption)).monospacedDigit()
                    .foregroundStyle(GL.ink2).multilineTextAlignment(.center)
            case .missed(let catchUp):
                Text("kimaradt").font(GLType.text(12.5, .medium, relativeTo: .caption)).foregroundStyle(GL.ink2)
                if catchUp {
                    Button { onCatchUp(m.slot) } label: {
                        Text("Pótlom").font(GLType.caption).foregroundStyle(GL.azure)
                            .padding(.horizontal, 12).frame(minHeight: 32)
                            .background(Capsule().fill(GL.azure.opacity(0.13)))
                            .frame(minHeight: 44).contentShape(.rect)
                    }
                    .buttonStyle(GLPressStyle())
                }
            case .now:
                Text("most").font(GLType.caption).foregroundStyle(GL.azure)
            case .upcoming(let when):
                Text(when).font(GLType.text(12.5, .medium, relativeTo: .caption)).foregroundStyle(GL.ink3).multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
        .onTapGesture { if isDone { selected = selected == m.slot ? nil : m.slot } }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(a11y(m))
        .accessibilityAddTraits(isDone ? .isButton : [])
        .opacity(isDone || isNow ? 1 : 0.92)
    }

    private func a11y(_ m: DayFour.Moment) -> String {
        switch m.state {
        case .done(let time, let energy):
            "\(m.title): kész \(naploTime(time, calendar: calendar))-kor" + (energy.map { ", energia \($0)" } ?? "")
        case .missed(let catchUp): "\(m.title): kimaradt" + (catchUp ? ", pótolható" : "")
        case .now: "\(m.title): most kitölthető"
        case .upcoming(let when): "\(m.title): \(when)"
        }
    }
}

/// − and + on frost: a count moved by one.
struct GLStepper: View {
    var minus: (() -> Void)?
    let plus: () -> Void
    var minusLabel: String
    var plusLabel: String

    var body: some View {
        HStack(spacing: 2) {
            button("minus", minusLabel, minus)
            button("plus", plusLabel, plus)
        }
    }

    private func button(_ symbol: String, _ label: String, _ action: (() -> Void)?) -> some View {
        Button { action?() } label: {
            Image(systemName: symbol).font(.system(size: 14, weight: .bold))
                .foregroundStyle(action == nil ? GL.ink3.opacity(0.5) : GL.azure)
                .frame(width: 36, height: 36)
                .background(Circle().fill(action == nil ? GL.frostLow : GL.azure.opacity(0.13)))
                .frame(width: 44, height: 44).contentShape(.rect)
        }
        .buttonStyle(GLPressStyle())
        .disabled(action == nil)
        .accessibilityLabel(label)
    }
}
