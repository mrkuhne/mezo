import SwiftUI
import BoopCore
import BoopDesign

/// **Napló in Porcelán** (experiment mezo-r36n9.438): how am I, what happened? The same stores, rules, sheets and
/// covers as `NaploPage` (same init) — only the face is new: the day's four moments on the plinth, Atlas's line about
/// the day, the averages as a free carousel, the manual rows as a raised shelf, the automatic ones pressed in, the
/// journal as a writing well. The selected day is the shell's (`PCChromeState.day`); `selected == nil` is today.
struct PNaploPage: View {
    let onTab: (VKTab) -> Void
    /// „A heted”: the door opens the weekly page.
    var onHeted: () -> Void = {}

    @Environment(PCChromeState.self) private var chrome: PCChromeState?
    @Environment(AHetedStore.self) private var aHeted: AHetedStore?
    @Environment(RitmusEnvironment.self) private var env: RitmusEnvironment?
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(DayReviewStore.self) private var dayReviews: DayReviewStore?
    @Environment(\.foodClient) private var food
    @Environment(\.openPick) private var openPick
    @Environment(\.openAccount) private var openAccount
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var etel = EtelStore()
    /// The day's Kaja score — the same number the Kaja page shows.
    @State private var kaja: KajaDay?
    @State private var selected: String?
    @State private var pastBrief: Brief?
    @State private var markNote: String?
    @State private var draft = ""
    @State private var saving = false
    @State private var journalProblem: String?
    @FocusState private var typing: Bool
    @State private var calendarOpen = false
    /// The log sheet of „Másik napra" / „Hozzáírás" (Porcelán's `JournalSheet`).
    @State private var journalOpen = false
    @State private var toast: String?
    /// A missed moment of the shown day, caught up from the four moments.
    @State private var catchUpCover: NaploFourCover?

    var body: some View {
        PCPage(tab: .naplo, lean: .pale) {
            PCHeader(isToday: selected == nil, onCalendar: { if env != nil { calendarOpen = true } },
                     onSettings: openAccount, onToday: { pickDay(nil) })
        } content: {
            if let env {
                PCWeekStrip(days: weekDays(env), onPick: { pickDay($0) },
                            onShift: { weeks in pickDay(NaploWeek.shift(day(env), weeks: weeks, today: env.today)) })
                    .padding(.bottom, -8)
                content(env)
            } else {
                placeholder
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .task(id: env.map(ObjectIdentifier.init)) {
            #if DEBUG
            if let day = UserDefaults.standard.string(forKey: "naploDay"), env != nil { pickDay(day) }
            #endif
            await refresh()
        }
        // a page opened later, or another page's pick, moves this page to the shared day
        .task(id: "\(chrome?.day.map(maDayString) ?? "")|\(env != nil)") { syncFromChrome() }
        .onChange(of: chrome?.day) { syncFromChrome() }
        .task(id: "\(selected ?? "")|\(env != nil)|\(dayReviews != nil)") {
            if let env, let d = selected, d != env.today { await dayReviews?.load(d) }
        }
        .onChange(of: scenePhase) { _, p in if p == .active { Task { await refresh() } } }
        .onChange(of: env?.mealDraftsTick) { Task { await loadFood() } }
        .animation(reduceMotion ? PCMotion.fade : PCMotion.component, value: selected)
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
                                marks: NaploPage.entryMarks(env), latest: BoopClock.now()) { picked in
                    calendarOpen = false
                    pickDay(NaploPage.ymd(picked, calendar: env.calendar))
                }
                .vkSheetStyle()
            }
        }
        .sheet(isPresented: $journalOpen) {
            PNaploJournalSheet { text in
                journalOpen = false
                if let text { toast = text }
            }
        }
        .vkToast($toast)
        #if DEBUG
        // Simulator review: `-naploCalendar YES` opens the calendar.
        .task(id: env != nil) { if env != nil, UserDefaults.standard.bool(forKey: "naploCalendar") { calendarOpen = true } }
        #endif
        .toolbar {
            // the keyboard's own bar covers the well's buttons while typing: the save lives here too
            ToolbarItemGroup(placement: .keyboard) {
                if typing, let env {
                    Button { Task { await saveJournal(env) } } label: { Image(systemName: "checkmark") }
                        .accessibilityLabel("Mentés")
                        .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || saving)
                }
                Spacer()
                Button { typing = false } label: { Image(systemName: "keyboard.chevron.compact.down") }
                    .accessibilityLabel("Billentyűzet elrejtése")
            }
        }
    }

    // MARK: - Day (nil = today; the shell's day is the source of truth)

    /// The chosen day; today until another is picked.
    private func day(_ env: RitmusEnvironment) -> String { selected ?? env.today }

    /// The user picked a day on this page: the shell's day follows, and this page moves at once.
    private func pickDay(_ ymd: String?) {
        guard let env else { return }
        if let ymd, ymd > env.today { return }   // a day that has not come yet is not pickable
        let target: String? = (ymd == nil || ymd == env.today) ? nil : ymd
        chrome?.pick(target.flatMap(pcDate))
        apply(target)
    }

    /// Another page (or the shell) changed the shared day.
    private func syncFromChrome() {
        guard let chrome, let env else { return }
        let d = chrome.day.map(maDayString)
        apply(d == env.today ? nil : d)
    }

    /// Moves this page to a day (nil = today) and drops everything that belonged to the previous one.
    private func apply(_ next: String?) {
        guard next != selected else { return }
        selected = next
        pastBrief = nil
        markNote = nil
        kaja = nil   // never the previous day's score under the new date
        Task { await loadFood(); await loadPastBrief() }
    }

    private func weekDays(_ env: RitmusEnvironment) -> [VKWeekDay] {
        let d = day(env)
        return NaploWeek.days(today: env.today, selected: d) { NaploWeek.hasEntry(env.ledger.ledger(for: $0)) }.map { w in
            VKWeekDay(date: w.id, letter: w.letter, number: w.number, isToday: w.isToday, isSelected: w.isSelected,
                      mark: w.hasEntry ? .done : .none, accessibility: w.accessibility)
        }
    }

    // MARK: - Data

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

    // MARK: - Placeholder

    private var placeholder: some View {
        VStack(alignment: .leading, spacing: PC.groupGap) {
            VStack(alignment: .leading, spacing: PC.gap) {
                HStack(spacing: 16) {
                    PCObject("pc-obj-naplo", fallback: "book.closed.fill", hue: .neutral, size: 116)
                    VStack(alignment: .leading, spacing: 10) { PCBone(width: 150, height: 11); PCBone(width: 90, height: 40, radius: 12) }
                    Spacer(minLength: 0)
                }
                PCBone(height: 150, radius: PC.tileRadius)
                PCBone(height: 110, radius: PC.tileRadius)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Töltöm a naplódat")
            if let aHeted { PNaploHetedDoor(store: aHeted, onOpen: onHeted) }
        }
    }

    // MARK: - Sections

    @ViewBuilder private func content(_ env: RitmusEnvironment) -> some View {
        let d = day(env)
        let isToday = d == env.today
        let ledger = env.ledger.ledger(for: d)
        let brief = isToday ? morning?.brief : pastBrief
        let moments = DayFour.build(date: d, today: env.today, checkIns: ledger.checkIns, closed: ledger.close != nil,
                                    now: BoopClock.now(), calendar: env.calendar)
        let averages = NaploDayAverages.build(
            day: ledger.checkIns,
            previous: NaploDayAverages.previousDays(d).map { env.ledger.ledger(for: $0).checkIns })

        // hero: the four moments on the plinth
        PNaploHero(
            moments: moments, calendar: env.calendar, checkIns: ledger.checkIns,
            detail: { c in
                PNaploCheckInDetail(heading: "\(CheckinDone.slotName(c.slot).uppercased()) · \(CheckinFlow.clock(c.capturedAt, env.calendar))",
                                    pending: env.showsPending(c, date: d), answers: CheckinDone.answers(c), note: c.note,
                                    snapshot: CheckinDone.figures(c))
            },
            onNow: { slot in openPick(.cover(slot == "20:00" ? .este : .checkin)) },
            onCatchUp: { slot in catchUpCover = NaploFourCover(date: d, slot: slot) },
            onNew: isToday ? { openPick(.cover(.checkin)) } : nil)

        atlasLine(env, day: d, isToday: isToday, moments: moments, averages: averages, ledger: ledger)

        if !averages.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                PCGroupHead("A napod átlaga")
                PCCarousel(items: averages) { PNaploAveragePage(item: $0) }
            }
        }

        if let aHeted { PNaploHetedDoor(store: aHeted, onOpen: onHeted) }   // right under the day's check-ins

        VStack(alignment: .leading, spacing: 14) {
            PCGroupHead(isToday ? "Kézi rögzítés" : "Kézi rögzítés · ezen a napon")
            manualRows(env, day: d, isToday: isToday)
        }

        VStack(alignment: .leading, spacing: 14) {
            PCGroupHead(isToday ? "Mai bejegyzések" : "Bejegyzések")
            PNaploJournalWell(lines: ledger.journal, calendar: env.calendar, draft: $draft, typing: $typing,
                              saving: saving, problem: journalProblem,
                              onSave: { Task { await saveJournal(env) } }, onLonger: { journalOpen = true },
                              isToday: isToday)
        }

        VStack(alignment: .leading, spacing: 14) {
            PCGroupHead("Automatikus")
            autoRows(env, day: d, brief: brief?.date == d ? brief : nil)
        }
    }

    // MARK: - Atlas's line about the day

    /// Atlas on a past day: his own text when there is one (with the day's highlights); otherwise one plain sentence
    /// built from what the day holds. Never a made-up number.
    @ViewBuilder private func atlasLine(_ env: RitmusEnvironment, day d: String, isToday: Bool, moments: [DayFour.Moment],
                                        averages: [NaploDayAverage], ledger: DayLedger) -> some View {
        let title = isToday ? "Atlas a mai napodról" : "Atlas erről a napról"
        if !isToday, let review = dayReviews?.review(for: d) {
            VStack(alignment: .leading, spacing: 10) {
                PCAtlasNote(title: title, text: review.good + (review.next.map { "\n\nMásnapra: \($0)" } ?? ""))
                if !review.chips.isEmpty {
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(review.chips, id: \.self) { chip in
                                PCStatusPill(chip.label, hue: chip.tone == .good ? .recovery : (chip.tone == .watch ? .load : .neutral))
                            }
                        }
                        .padding(.horizontal, 2)
                    }
                    .scrollIndicators(.hidden)
                }
            }
        } else if let line = plainLine(moments: moments, averages: averages, ledger: ledger, isToday: isToday) {
            PCAtlasNote(title: title, text: line)
        }
    }

    private func plainLine(moments: [DayFour.Moment], averages: [NaploDayAverage], ledger: DayLedger, isToday: Bool) -> String? {
        let done = moments.filter { if case .done = $0.state { true } else { false } }.count
        let lines = ledger.journal.filter { !($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count
        guard done > 0 || lines > 0 else {
            return nil   // the empty-state sentence is hidden: the primary button already says what to do
        }
        var parts = ["a négy bejelentkezésből \(done) kész"]
        if let e = averages.first(where: { $0.id == "energy" })?.day { parts.append("az energiád átlaga \(naploOneDecimal(e))") }
        if lines > 0 { parts.append("\(lines) naplósor") }
        let sentence = parts.joined(separator: ", ")
        return (isToday ? "Eddig " : "Ezen a napon ") + sentence + "."
    }

    // MARK: - Manual rows

    @ViewBuilder private func manualRows(_ env: RitmusEnvironment, day d: String, isToday: Bool) -> some View {
        let _ = env.marksTick   // redraw on every tap and server read
        let counts = env.dayMarks.counts(day: d)
        let water = etel.day.map { (ml: Int($0.consumed.water.rounded()), target: Int($0.targets.water.rounded())) }
        let canWrite = NaploPage.markWritable(d, today: env.today)

        PCTray {
            PNaploRow(symbol: "drop.fill", hue: .naploWaterHue, title: "Víz",
                      value: water.map { w in w.target > 0 ? "\(naploWater(w.ml)) / \(naploWater(w.target))" : naploWater(w.ml) }
                        ?? (etel.dayProblem != nil ? "most nem elérhető" : "–")) {
                if water != nil {
                    PCRoundButton("plus", label: "Két deci víz") { Task { markNote = await etel.addWater(200) } }.accessibilityHidden(true)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(water.map { "Víz: \(naploWater($0.ml))" + ($0.target > 0 ? ", a cél \(naploWater($0.target))" : "") }
                                ?? "Víz: nincs adat")
            .accessibilityActions {
                if water != nil {
                    Button("Két deci víz hozzáadása") { Task { markNote = await etel.addWater(200) } }
                }
            }
            PCRule(inset: 66)
            markRow(env, .caffeine, day: d, count: counts[.caffeine], canWrite: canWrite)
            PCRule(inset: 66)
            markRow(env, .alcohol, day: d, count: counts[.alcohol], canWrite: canWrite)
            if isToday {
                PCRule(inset: 66)
                Button { openPick(.quick(.supplements)) } label: {
                    PNaploRow(symbol: "pills.fill", hue: .recovery, title: "Kiegészítők", value: nil, opens: true)
                }
                .buttonStyle(PCPress())
                .accessibilityLabel("Kiegészítők. Megnyitja a mai adagokat.")
            }
            PCRule(inset: 66)
            Button { openPick(.quick(.sport)) } label: {
                PNaploRow(symbol: "figure.run", hue: .recovery, title: "Sport rögzítése", value: nil, opens: true)
            }
            .buttonStyle(PCPress())
            .accessibilityLabel("Sport rögzítése")
        }
        if let markNote {
            Text(markNote).font(PCFont.footnote).foregroundStyle(PC.ink3)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
                .accessibilityAddTraits(.updatesFrequently)
        }
    }

    private func markRow(_ env: RitmusEnvironment, _ kind: DayMarkKind, day d: String, count: Int?, canWrite: Bool) -> some View {
        let (icon, hue, title, unit, one): (String, PCHue, String, String, String) = switch kind {
        case .caffeine: ("cup.and.heat.waves.fill", .load, "Koffein", "csésze", "Egy csésze")
        case .alcohol: ("wineglass.fill", .naploPinkHue, "Alkohol", "ital", "Egy ital")
        }
        let c = count ?? 0
        let minus: (() -> Void)? = c > 0 ? { Task { await mark(env, kind, delta: -1, day: d) } } : nil
        let plus: () -> Void = { Task { await mark(env, kind, delta: 1, day: d) } }
        return PNaploRow(symbol: icon, hue: hue, title: title, value: count.map { "\($0) \(unit)" } ?? "– \(unit)",
                         valueColor: count == nil ? PC.ink3 : PC.ink2) {
            if canWrite { PNaploStepper(minus: minus, plus: plus) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): \(c) \(unit)")
        .accessibilityActions {
            if canWrite {
                Button("\(one) hozzáadása", action: plus)
                if let minus { Button("\(one) levonása", action: minus) }
            }
        }
    }

    // MARK: - Automatic rows

    @ViewBuilder private func autoRows(_ env: RitmusEnvironment, day d: String, brief: Brief?) -> some View {
        let n = numbers(env, day: d, brief: brief)
        let loading = brief == nil

        // Edzés opens the Edzés page, so it is the one raised line here
        Button { onTab(.edzes) } label: {
            PCTile(padding: 0) {
                PNaploRow(symbol: "dumbbell.fill", hue: .load, title: "Edzés",
                          value: n.edzes.map { "\($0) perc" } ?? (brief?.day.session.map { _ in "tervezett" } ?? "0 perc"),
                          valueColor: n.edzes == nil ? PC.ink3 : PC.ink2, opens: true)
            }
        }
        .buttonStyle(PCPress())
        .accessibilityLabel("Edzés: " + (n.edzes.map { "\($0) perc" } ?? "nincs kész edzés"))
        .accessibilityHint("Megnyitja az Edzés oldalt")

        PNaploWellList {
            PNaploRow(symbol: "figure.walk", hue: .load, title: "Lépés",
                      value: n.steps.map { "\(naploGrouped($0)) / \(naploGrouped(n.stepsGoal))" } ?? (loading ? "–" : "nincs adat")) {
                if let steps = n.steps {
                    PCDial(value: Double(steps), max: Double(max(n.stepsGoal, 1)), hue: .load, size: 40, valueText: "",
                           accessibilityName: "Lépés")
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(n.steps.map { "Lépés: \($0), a cél \(n.stepsGoal)" } ?? "Lépés: nincs adat")
            PCRule(inset: 66)
            PNaploRow(symbol: "heart.fill", hue: .recovery, title: "Kardió", value: n.kardio.map { "\($0) perc" } ?? "0 perc",
                      valueColor: n.kardio == nil ? PC.ink3 : PC.ink2)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Kardió: \(n.kardio ?? 0) perc")
            PCRule(inset: 66)
            stressRow(n.stress)
            PCRule(inset: 66)
            PNaploRow(symbol: "fork.knife", hue: .food, title: "Kaja-pontszám",
                      value: n.kaja.map { "\($0) / 100" }
                        ?? (kaja?.locked == true ? "még zárva" : (etel.day != nil || etel.dayProblem != nil ? "nincs pontszám" : "–")),
                      valueColor: n.kaja == nil ? PC.ink3 : PC.ink2) {
                if let score = n.kaja {
                    PCDial(value: Double(score), max: 100, hue: .food, size: 40, valueText: "", accessibilityName: "Kaja-pontszám")
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(n.kaja.map { "Kaja-pontszám: \($0) a százból" } ?? "Kaja-pontszám: nincs még")
        }
    }

    private func stressRow(_ s: NaploNumbers.Stress?) -> some View {
        let word: String? = s.flatMap { s in
            switch s.tone {
            case .worse: "magasabb a szokottnál"
            case .better: "alacsonyabb a szokottnál"
            case .neutral: s.baseline == nil ? nil : "a szokott szinten"
            }
        }
        let color: Color = switch s?.tone { case .worse: PC.worse; case .better: PC.better; default: PC.ink2 }
        let value = s.map { s in ["\(s.value) / 10", word].compactMap { $0 }.joined(separator: " · ") } ?? "nincs bejelentkezés"
        return PNaploRow(symbol: "waveform.path.ecg", hue: .naploStressHue, title: "Stressz", value: value,
                         valueColor: s == nil ? PC.ink3 : color)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Stressz: " + (s.map { "\($0.value) a tízből" + (word.map { ", \($0)" } ?? "") } ?? "nincs bejelentkezés"))
    }

    // MARK: - Actions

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

private extension PCHue {
    static let naploWaterHue = PCHue(strong: PC.fat, soft: PC.fat.opacity(0.16), text: PC.ink)
    static let naploPinkHue = PCHue(strong: PC.protein, soft: PC.protein.opacity(0.16), text: PC.ink)
    static let naploStressHue = PCHue(strong: PC.worse, soft: PC.worse.opacity(0.14), text: PC.ink)
}
