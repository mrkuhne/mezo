import SwiftUI
import BoopCore
import BoopDesign

/// **Napló** in the Kavics look (`mezo-r36n9.435`, spec `docs/superpowers/research/atlas-kavics/01-design-rendszer.md` §6):
/// „Hogyan vagyok?”. Glance: the day's four check-ins as an arc of four pebbles + the journal. Explore: the day's
/// averages as a 2 × 2 bento, the manual tiles, „A heted”, „Atlas a napról” on a past day. Deep: the automatic rows.
///
/// The state, the tasks, the race guards and the presentations are `NaploPage`'s, copied verbatim (its audit traps
/// explain each); only the `body` and the blocks are new. The blocks live in `KVNaploSections.swift`.
struct KVNaploPage: View {
    let onTab: (VKTab) -> Void
    /// „A heted”: the row opens the weekly page.
    var onHeted: () -> Void = {}
    @Environment(AHetedStore.self) var aHeted: AHetedStore?
    @Environment(TestadatokStore.self) var testadatok: TestadatokStore?

    @Environment(RitmusEnvironment.self) var env: RitmusEnvironment?
    @Environment(MorningStore.self) var morning: MorningStore?
    @Environment(\.foodClient) var food
    @Environment(\.openPick) var openPick
    @Environment(\.scenePhase) var scenePhase
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.dynamicTypeSize) var typeSize
    @Environment(KVShell.self) var kvShell: KVShell?
    @State var etel = EtelStore()
    /// The day's Kaja score — the same number the Kaja page shows.
    @State var kaja: KajaDay?
    @State var selected: String?
    @Environment(DayReviewStore.self) var dayReviews: DayReviewStore?
    @State var pastBrief: Brief?
    @State var markNote: String?
    @State var draft = ""
    @State var saving = false
    @State var journalProblem: String?
    @FocusState var typing: Bool
    @State var calendarOpen = false
    /// A missed moment of the shown day, caught up from the pebbles.
    @State var catchUpCover: NaploFourCover?
    /// The done pebble whose answers are open under the arc (page-local, as the old scene's own state).
    @State var openSlot: String?
    /// Ticks on a saved journal line: the success haptic.
    @State var savedTick = 0

    var body: some View {
        ScrollViewReader { proxy in
            page
                #if DEBUG
                // Simulator review: `-naploScroll manual|auto|heted`, `-naploDay yyyy-MM-dd`.
                .task {
                    guard let to = UserDefaults.standard.string(forKey: "naploScroll") else { return }
                    try? await Task.sleep(for: .milliseconds(900))
                    withAnimation { proxy.scrollTo(to, anchor: .top) }
                }
                #endif
        }
        .scrollDismissesKeyboard(.interactively)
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
        .kvFollowDay(mine: selected) { day in
            guard let env else { return }
            if let day, day > env.today { return }   // the journal cannot show a future day
            pick(day ?? env.today)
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
        .sheet(isPresented: $calendarOpen) {
            if let env {
                let d = day(env)
                KVCalendarSheet(selected: NaploCatchUpModel.noon(d, calendar: env.calendar) ?? BoopClock.now(), hue: .mist,
                                marks: NaploPage.entryMarks(env), latest: BoopClock.now()) { picked in
                    calendarOpen = false
                    pick(NaploPage.ymd(picked, calendar: env.calendar))
                }
                .kvSheetStyle()
            }
        }
        #if DEBUG
        // Simulator review: `-naploCalendar YES` opens the calendar.
        .task(id: env != nil) { if env != nil, UserDefaults.standard.bool(forKey: "naploCalendar") { calendarOpen = true } }
        #endif
        .toolbar {
            // the keyboard's own bar covers the field's buttons while typing: the save lives here too
            ToolbarItemGroup(placement: .keyboard) {
                if typing, let env {
                    Button { Task { await saveJournal(env) } } label: { Label("Mentés", systemImage: "checkmark") }
                        .labelStyle(.iconOnly)
                        .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || saving)
                }
                Spacer()
                Button { typing = false } label: { Label("Kész", systemImage: "keyboard.chevron.compact.down") }
                    .labelStyle(.iconOnly)
            }
        }
    }

    // MARK: - The page frame

    private var page: some View {
        let today = env?.today ?? KVDates.ymd(.now)
        let d = env.map(day) ?? today
        let _ = env?.marksTick   // the manual counts redraw on every tap and server read
        let date = KVDates.date(d) ?? .now
        return KVPage(head: KVHead(tab: .naplo, dateTitle: KVDates.title(date), dateShort: KVDates.short(date),
                                   isToday: d == today,
                                   week: KVDates.week(selected: d, today: today, mark: { ymd in
                                       guard let env, ymd <= today else { return .none }
                                       return NaploWeek.hasEntry(env.ledger.ledger(for: ymd)) ? .dot : .none
                                   }, word: { _, m in m == .dot ? "Van bejegyzés." : (env == nil ? "" : "Nincs bejegyzés.") })),
                      onPickDay: { pick($0) },
                      onWeek: { weeks in pick(NaploWeek.shift(d, weeks: weeks, today: today)) },
                      onCalendar: { if env != nil { calendarOpen = true } },
                      onToday: { pick(today) }) {
            VStack(alignment: .leading, spacing: 0) {
                if let env {
                    content(env)
                } else {
                    placeholder
                }
            }
            .padding(.top, KV.s8)
        }
    }

    /// The loading look: the shape of what is coming (the old `NaploPlaceholderCards`, „Töltöm a naplódat”).
    private var placeholder: some View {
        VStack(alignment: .leading, spacing: KV.s16) {
            KVSkeletonCard(lines: 3, height: 220)
            KVSkeletonCard(lines: 2, height: 140)
            KVSkeletonCard(lines: 2, height: 140)
            hetedRow
        }
        .padding(.horizontal, KV.margin)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Töltöm a naplódat")
    }

    // MARK: - State glue (verbatim from `NaploPage`)

    /// The chosen day; today until the owner picks another.
    func day(_ env: RitmusEnvironment) -> String { selected ?? env.today }

    func pick(_ day: String) {
        guard let env else { return }
        let next: String? = day == env.today ? nil : day
        guard next != selected else { return }
        selected = next
        pastBrief = nil
        markNote = nil
        kaja = nil   // never the previous day's score under the new date (final review I-2)
        openSlot = nil
        kvShell?.day = next   // the five pages share the day
        Task { await loadFood(); await loadPastBrief() }
    }

    func refresh() async {
        async let food: Void = loadFood()
        async let naplo: Void = env?.refreshNaplo() ?? ()
        async let marks: Void = env?.refreshDayMarks() ?? ()
        async let past: Void = loadPastBrief()
        _ = await (food, naplo, marks, past)
    }

    func loadFood() async {
        guard let food, let env else { return }
        let d = day(env)
        let when = d == env.today ? BoopClock.now() : (NaploCatchUpModel.noon(d, calendar: env.calendar) ?? BoopClock.now())
        async let k = try? food.kajaDay(on: when, week: false)
        await etel.loadDay(food: food, now: when)
        let result = await k
        if day(env) == d { kaja = result }   // a late answer for a day no longer picked is dropped
    }

    func loadPastBrief() async {
        guard let env, let morning, let d = selected, d != env.today else { return }
        let b = try? await morning.brief(for: d)
        if selected == d { pastBrief = b }
    }

    func mark(_ env: RitmusEnvironment, _ kind: DayMarkKind, delta: Int, day: String) async {
        do {
            try await env.stepDayMark(kind, by: delta, day: day)
            markNote = nil
        } catch {
            markNote = "Most nem sikerült elmenteni — próbáld újra."
        }
    }

    func saveJournal(_ env: RitmusEnvironment) async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !saving else { return }
        saving = true
        defer { saving = false }
        do {
            try await env.captureJournal(text: text, at: BoopClock.now())
            draft = ""
            journalProblem = nil
            typing = false
            savedTick += 1
        } catch {
            journalProblem = "Most nem sikerült elmenteni — próbáld újra."
        }
    }

    func numbers(_ env: RitmusEnvironment, day d: String, brief: Brief?) -> NaploNumbers {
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

    // MARK: - Sections in reading order

    @ViewBuilder private func content(_ env: RitmusEnvironment) -> some View {
        let d = day(env)
        let isToday = d == env.today
        let ledger = env.ledger.ledger(for: d)
        let brief = isToday ? morning?.brief : pastBrief
        let averages = NaploDayAverages.build(
            day: ledger.checkIns,
            previous: NaploDayAverages.previousDays(d).map { env.ledger.ledger(for: $0).checkIns })
        // the numbers of the visible sections, counted at run time
        let nAverage = averages.isEmpty ? nil : 2
        let nManual = averages.isEmpty ? 2 : 3
        let nHeted = aHeted == nil ? nil : nManual + 1
        let nAuto = nManual + (nHeted == nil ? 1 : 2)

        // „Atlas a napról”: a past day starts with Atlas's text about it, when there is one.
        if !isToday, let review = dayReviews?.review(for: d) {
            atlasReview(review).padding(.horizontal, KV.margin).padding(.bottom, KV.s16).kvArrive(0)
        }

        fourCard(env, day: d, isToday: isToday, ledger: ledger)
            .padding(.horizontal, KV.margin).kvArrive(1)

        journalSection(env, ledger: ledger, isToday: isToday).kvArrive(2)

        if let nAverage { averageSection(averages, index: nAverage).kvArrive(3) }

        manualSection(env, day: d, isToday: isToday, index: nManual).id("manual").kvArrive(4)

        if let nHeted {
            VStack(alignment: .leading, spacing: 0) {
                KVSectionLabel(index: nHeted, title: "A heted", hue: .mist)
                hetedRow.padding(.horizontal, KV.margin)
            }
            .kvArrive(5)
        }

        autoSection(env, day: d, brief: brief?.date == d ? brief : nil, index: nAuto).id("auto")
    }
}
