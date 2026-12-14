import SwiftUI
import BoopCore
import BoopDesign

/// **Napló** — the second tab (spec §5.5, §8, §11, `mezo-r36n9.288.5`; reshaped on the owner's feedback the same
/// day): the week's days on top to jump between, then the chosen day's check-in, its manual rows (víz, kávé, ital,
/// kiegészítők, sport), its journal lines and its automatic rows (lépés, edzés, kardió, stressz, kaja-pontszám), one
/// line each. The check-in, the evening close and the quick sheets are the existing screens; every presentation
/// hangs at this page's level (boop-ios.md §9). Older days come from the week strip and the top-left calendar (`.288.15`).
struct NaploPage: View {
    let onTab: (VKTab) -> Void
    /// „A heted” (mezo-r36n9.320): the row at the top opens the weekly page.
    var onHeted: () -> Void = {}
    @Environment(AHetedStore.self) private var aHeted: AHetedStore?

    @Environment(RitmusEnvironment.self) private var env: RitmusEnvironment?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(\.foodClient) private var food
    @Environment(\.openPick) private var openPick
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.openAccount) private var openAccount
    /// The day every main page follows (mezo-r36n9.429).
    @Environment(AtlasDay.self) private var atlasDay: AtlasDay?
    @State private var etel = EtelStore()
    /// The day's Kaja score (mezo-r36n9.288.8) — the same number the Kaja page shows.
    @State private var kaja: KajaDay?
    @State private var selected: String?
    @Environment(DayReviewStore.self) private var dayReviews: DayReviewStore?
    @State private var pastBrief: Brief?
    @State private var markNote: String?
    @State private var draft = ""
    @State private var saving = false
    @State private var journalProblem: String?
    @FocusState private var typing: Bool
    @State private var calendarOpen = false
    /// A missed moment of the shown day, caught up from the „Mai négy" strip.
    @State private var catchUpCover: NaploFourCover?

    var body: some View {
        ScrollViewReader { proxy in
            RZPage(tone: .naplo, header: headerSpec, week: weekStrip) {
                if let env {
                    content(env)
                } else {
                    NaploPlaceholderCards()
                    hetedRow
                }
            }
            .scrollDismissesKeyboard(.interactively)
            #if DEBUG
            // Simulator review: `-naploScroll manual|auto|heted`, `-naploDay yyyy-MM-dd`.
            .task {
                guard let to = UserDefaults.standard.string(forKey: "naploScroll") else { return }
                try? await Task.sleep(for: .milliseconds(900))
                proxy.scrollTo(to, anchor: .top)
            }
            #endif
        }
        .onChange(of: atlasDay?.picked, initial: true) { _, day in adopt(day) }
        .onChange(of: env.map(ObjectIdentifier.init)) { _, _ in adopt(atlasDay?.picked) }
        .task(id: env.map(ObjectIdentifier.init)) {
            #if DEBUG
            if let day = UserDefaults.standard.string(forKey: "naploDay"), env != nil { pick(day) }
            #endif
            await refresh()
        }
        .task(id: "\(selected ?? "")|\(env != nil)|\(dayReviews != nil)") {
            if let env, let d = selected, d != env.today { await dayReviews?.load(d) }
        }
        .onChange(of: scenePhase) { _, p in if p == .active { Task { await refresh() } } }
        .onChange(of: env?.mealDraftsTick) { Task { await loadFood() } }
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
                VKCalendarSheet(selected: NaploCatchUpModel.noon(d, calendar: env.calendar) ?? BoopClock.now(), hue: .terheles,
                                marks: Self.entryMarks(env), latest: BoopClock.now()) { picked in
                    calendarOpen = false
                    pick(Self.ymd(picked, calendar: env.calendar))
                }
                .vkSheetStyle()
            }
        }
        #if DEBUG
        // Simulator review: `-naploCalendar YES` opens the calendar.
        .task(id: env != nil) { if env != nil, UserDefaults.standard.bool(forKey: "naploCalendar") { calendarOpen = true } }
        #endif
        .toolbar {
            // the keyboard's own bar covers the card's buttons while typing: the save lives here too
            ToolbarItemGroup(placement: .keyboard) {
                if typing, let env {
                    Button { Task { await saveJournal(env) } } label: { Image(systemName: "checkmark") }
                        .accessibilityLabel("Mentés")
                        .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || saving)
                }
                Spacer()
                Button { typing = false } label: { Image(systemName: "keyboard.chevron.compact.down") }
                    .accessibilityLabel("Kész")
            }
        }
    }

    /// „yyyy-MM-dd" of a picked calendar day in the ledger's calendar.
    static func ymd(_ date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// The calendar's dots: the days of the last 90 that hold a check-in, an evening close or a journal line (the
    /// week strip's rule).
    static func entryMarks(_ env: RitmusEnvironment) -> Set<String> {
        guard let noon = NaploCatchUpModel.noon(env.today, calendar: env.calendar) else { return [] }
        return Set((0..<90).compactMap { back -> String? in
            guard let d = env.calendar.date(byAdding: .day, value: -back, to: noon) else { return nil }
            let key = ymd(d, calendar: env.calendar)
            return NaploWeek.hasEntry(env.ledger.ledger(for: key)) ? key : nil
        })
    }

    /// The chosen day; today until the owner picks another.
    private func day(_ env: RitmusEnvironment) -> String { selected ?? env.today }

    private func pick(_ day: String) {
        guard let env else { return }
        let next: String? = day == env.today ? nil : day
        guard next != selected else { return }
        selected = next
        if atlasDay?.picked != next { atlasDay?.picked = next }
        pastBrief = nil
        markNote = nil
        kaja = nil   // never the previous day's score under the new date (final review I-2)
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
        if day(env) == d { kaja = result }   // a late answer for a day no longer picked is dropped
    }

    private func loadPastBrief() async {
        guard let env, let morning, let d = selected, d != env.today else { return }
        let b = try? await morning.brief(for: d)
        if selected == d { pastBrief = b }
    }

    // MARK: - Hero

    @ViewBuilder private var hetedRow: some View {
        if let aHeted { AHetedNaploRow(store: aHeted, onOpen: onHeted).id("heted") }
    }

    private var headerSpec: RZHeaderSpec {
        RZHeaderSpec(title: "Napló", dateLine: headDate, isToday: selected == nil,
                     onCalendar: { if env != nil { calendarOpen = true } },
                     onToday: { if let env { pick(env.today) } },
                     onAccount: openAccount)
    }

    /// The week's days, mapped from the page's own week model; a swipe moves a week, never past today.
    private var weekStrip: RZWeekStrip? {
        guard let env else { return nil }
        let d = day(env)
        let days = NaploWeek.days(today: env.today, selected: d) { NaploWeek.hasEntry(env.ledger.ledger(for: $0)) }
            .map { w in
                RZWeekDay(id: w.id, letter: w.letter, number: w.number, isToday: w.isToday, isSelected: w.isSelected,
                          isDisabled: w.isFuture, mark: w.hasEntry ? .dot : .none, accessibility: w.accessibility)
            }
        return RZWeekStrip(days: days, accent: RZTone.naplo.accent, onPick: pick,
                           onShift: { weeks in pick(NaploWeek.shift(d, weeks: weeks, today: env.today)) })
    }

    /// Another main page picked a day: follow it when it is today or earlier.
    private func adopt(_ ymd: String?) {
        guard let env else { return }
        if let ymd, ymd > env.today { return }
        pick(ymd ?? env.today)
    }

    /// The header's date line: „Ma · december 13., szombat".
    private var headDate: String {
        guard let env else { return AtlasWeek.dateLine(Date()) }
        let d = day(env)
        let today = AtlasWeek.date(env.today) ?? Date()
        return AtlasWeek.dateLine(AtlasWeek.date(d) ?? today, today: today)
    }

    // MARK: - Sections

    @ViewBuilder private func content(_ env: RitmusEnvironment) -> some View {
        let d = day(env)
        let isToday = d == env.today
        let ledger = env.ledger.ledger(for: d)
        let brief = isToday ? morning?.brief : pastBrief
        NaploFourScene(
            moments: DayFour.build(date: d, today: env.today, checkIns: ledger.checkIns, closed: ledger.close != nil,
                                   now: BoopClock.now(), calendar: env.calendar),
            calendar: env.calendar, checkIns: ledger.checkIns,
            detail: { c in
                AnyView(VKCheckInDetail(heading: "\(CheckinDone.slotName(c.slot).uppercased()) · \(CheckinFlow.clock(c.capturedAt, env.calendar))",
                                        pending: env.showsPending(c, date: d), answers: CheckinDone.answers(c), note: c.note,
                                        snapshot: CheckinDone.figures(c)))
            },
            onNow: { slot in openPick(.cover(slot == "20:00" ? .este : .checkin)) },
            onCatchUp: { slot in catchUpCover = NaploFourCover(date: d, slot: slot) },
            onNew: isToday ? { openPick(.cover(.checkin)) } : nil)
        // „Atlas a napról” (`mezo-r36n9.327`): a past day carries Atlas's text about it, when there is one.
        if !isToday, let review = dayReviews?.review(for: d) {
            NaploAtlasReview(review: review)
        }
        NaploAverageCarousel(items: NaploDayAverages.build(
            day: ledger.checkIns,
            previous: NaploDayAverages.previousDays(d).map { env.ledger.ledger(for: $0).checkIns }))
        hetedRow   // „A heted” right under the day's check-ins (owner, 2026-12-10)

        VStack(alignment: .leading, spacing: 12) {
            RZSectionHead("Kézi rögzítés").id("manual")
            manualRows(env, day: d, isToday: isToday)
        }

        VStack(alignment: .leading, spacing: 12) {
            RZSectionHead(isToday ? "Mai bejegyzések" : "Bejegyzések")
            NaploJournalCard(lines: ledger.journal, calendar: env.calendar, draft: $draft, typing: $typing,
                             saving: saving, problem: journalProblem,
                             onSave: { Task { await saveJournal(env) } }, onLonger: { openPick(.quick(.journal)) },
                             isToday: isToday)
        }

        RZOrnament()
        VStack(alignment: .leading, spacing: 12) {
            RZSectionHead("Automatikus").id("auto")
            autoRows(env, day: d, brief: brief?.date == d ? brief : nil)
        }
    }

    @ViewBuilder private func manualRows(_ env: RitmusEnvironment, day d: String, isToday: Bool) -> some View {
        let _ = env.marksTick   // redraw on every tap and server read
        let counts = env.dayMarks.counts(day: d)
        let water = etel.day.map { (ml: Int($0.consumed.water.rounded()), target: Int($0.targets.water.rounded())) }
        let canWrite = Self.markWritable(d, today: env.today)

        let stones = Group {
            NaploStone(icon: "drop.fill", stone: .teal, title: "Víz",
                       value: water.map { naploWater($0.ml) }
                          ?? (etel.dayProblem != nil ? "most nem elérhető" : "–"),
                       accessory: water == nil ? .none : .add("+2 dl", a11y: "Két deci víz hozzáadása") {
                           Task { markNote = await etel.addWater(200) }
                       },
                       a11y: water.map { "Víz: \(naploWater($0.ml))" + ($0.target > 0 ? ", a cél \(naploWater($0.target))" : "") }
                          ?? "Víz: nincs adat",
                       level: water.flatMap { $0.target > 0 ? Double($0.ml) / Double($0.target) : nil })
            markStone(env, .caffeine, day: d, count: counts[.caffeine], canWrite: canWrite)
            markStone(env, .alcohol, day: d, count: counts[.alcohol], canWrite: canWrite)
        }
        if typeSize.isAccessibilitySize {
            VStack(spacing: 12) { stones }
        } else {
            HStack(alignment: .top, spacing: 10) { stones }
        }
        if isToday {
            NaploRow(icon: "pills.fill", hue: VK.regen2, title: "Kiegészítők", value: nil, accessory: .arrow,
                     a11y: "Kiegészítők. Megnyitja a mai adagokat.") { openPick(.quick(.supplements)) }
        }
        NaploRow(icon: "figure.run", hue: VK.regen, title: "Sport rögzítése", value: nil, accessory: .arrow,
                 a11y: "Sport rögzítése") { openPick(.quick(.sport)) }
        if let markNote {
            Text(markNote).font(.footnote).foregroundStyle(RZ.ink2)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
                .accessibilityAddTraits(.updatesFrequently)
        }
    }

    private func markStone(_ env: RitmusEnvironment, _ kind: DayMarkKind, day d: String, count: Int?, canWrite: Bool) -> some View {
        let (icon, stone, title, unit, one): (String, RZJewelTile.Stone, String, String, String) = switch kind {
        case .caffeine: ("cup.and.heat.waves.fill", .copper, "Koffein", "csésze", "Egy csésze")
        case .alcohol: ("wineglass.fill", .peach, "Alkohol", "ital", "Egy ital")
        }
        let c = count ?? 0
        return NaploStone(icon: icon, stone: stone, title: title, value: "\(c)",
                          accessory: canWrite ? .stepper(minus: c > 0 ? { Task { await mark(env, kind, delta: -1, day: d) } } : nil,
                                                         plus: { Task { await mark(env, kind, delta: 1, day: d) } },
                                                         plusLabel: "\(one) hozzáadása", minusLabel: "\(one) levonása")
                                              : .none,
                          a11y: "\(title): \(c) \(unit)")
    }

    /// The server takes a day marker from seven days back to tomorrow (owner zone); older days only show.
    static func markWritable(_ day: String, today: String) -> Bool {
        day >= NaploDays.range(endingOn: today, count: 8).from && day <= today
    }

    @ViewBuilder private func autoRows(_ env: RitmusEnvironment, day d: String, brief: Brief?) -> some View {
        let n = numbers(env, day: d, brief: brief)
        let loading = brief == nil
        NaploRow(icon: "figure.walk", hue: VK.terheles, title: "Lépés",
                 value: n.steps.map { naploGrouped($0) } ?? (loading ? "–" : "nincs adat"),
                 accessory: n.steps.map { .ring(Double($0) / Double(max(n.stepsGoal, 1))) } ?? .none,
                 a11y: n.steps.map { "Lépés: \($0), a cél \(n.stepsGoal)" } ?? "Lépés: nincs adat")
        NaploRow(icon: "dumbbell.fill", hue: VK.terheles2, title: "Edzés",
                 value: n.edzes == nil ? (brief?.day.session.map { _ in "tervezett" } ?? "0 perc") : nil,
                 valueColor: n.edzes == nil ? RZ.ink3 : RZ.ink2, accessory: .arrow,
                 a11y: "Edzés: " + (n.edzes.map { "\($0) perc" } ?? "nincs kész edzés"),
                 onTap: { onTab(.edzes) },
                 figure: n.edzes.map { "\($0)" }, figureUnit: "perc")
        NaploRow(icon: "heart.fill", hue: VK.regen, title: "Kardió",
                 value: n.kardio == nil ? "0 perc" : nil, valueColor: n.kardio == nil ? RZ.ink3 : RZ.ink2,
                 a11y: "Kardió: \(n.kardio ?? 0) perc",
                 figure: n.kardio.map { "\($0)" }, figureUnit: "perc")
        stressRow(n.stress)
        NaploRow(icon: "fork.knife", hue: VK.carbs, title: "Étel-pontszám",
                 value: n.kaja.map { "\($0)" } ?? (kaja?.locked == true ? "még zárva" : (etel.day != nil || etel.dayProblem != nil ? "nincs pontszám" : "–")),
                 valueColor: n.kaja == nil ? RZ.ink3 : RZ.ink2,
                 accessory: n.kaja.map { .ring(Double($0) / 100) } ?? .none,
                 a11y: n.kaja.map { "Étel-pontszám: \($0) a százból" } ?? "Étel-pontszám: nincs még")
    }

    private func stressRow(_ s: NaploNumbers.Stress?) -> some View {
        let word: String? = s.flatMap { s in
            switch s.tone {
            case .worse: "magasabb a szokottnál"
            case .better: "alacsonyabb a szokottnál"
            case .neutral: s.baseline == nil ? nil : "a szokott szinten"
            }
        }
        let arrow: String? = s.flatMap { s in
            switch s.tone {
            case .worse: "arrow.up.right"
            case .better: "arrow.down.right"
            case .neutral: s.baseline == nil ? nil : "arrow.right"
            }
        }
        let color: Color = switch s?.tone { case .worse: RZ.alert; case .better: RZ.good; default: RZ.ink2 }
        return NaploRow(icon: "waveform.path.ecg", hue: VK.worse, title: "Stressz",
                        value: s == nil ? "nincs bejelentkezés" : nil,
                        valueColor: s == nil ? RZ.ink3 : color, valueSymbol: arrow,
                        a11y: "Stressz: " + (s.map { "\($0.value) a tízből" + (word.map { ", \($0)" } ?? "") } ?? "nincs bejelentkezés"),
                        figure: s.map { "\($0.value)" }, figureUnit: "/ 10")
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


/// „14:10" in the phone's calendar.
func naploTime(_ date: Date, calendar: Calendar) -> String {
    let c = calendar.dateComponents([.hour, .minute], from: date)
    return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
}

extension Date {
    func hourOf(_ calendar: Calendar) -> Int { calendar.component(.hour, from: self) }
}

/// The „Mai négy" strip's catch-up cover: the shown day and the missed moment's slot.
struct NaploFourCover: Identifiable {
    let date: String
    let slot: String
    var id: String { "\(date)-\(slot)" }
}
