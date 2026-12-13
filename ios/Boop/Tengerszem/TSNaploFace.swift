import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Tengerszem — the Napló face (design experiment `mezo-r36n9.432`, guide §6 and §10). The quietest of the five:
// a written page, not a dashboard. The blue-hour plate, the shared header, ONE mist pane with the day as a strip of
// moments and the one thing still open, then open ground — Atlas on a past day, the day's lines, the averages as
// stones — and the long tails folded (Kézi rögzítés, Automatikus) with A heted last. `NaploPage` keeps every state,
// loader, sheet and cover; this file only draws, calling the host's own builders and actions.

extension NaploPage {
    var tsFace: some View {
        ScrollViewReader { proxy in
            TSPage(weather: .naplo, title: "Napló", compactDate: TSDay.shared.compact,
                   onCompactDate: { tsOpenCalendar() }, hour: TSDay.shared.plateHour,
                   refresh: { await refresh() }) {
                TSMainHeader(tab: .naplo, marks: env.map { tsMarks($0) } ?? [:], markHint: "van bejegyzés",
                             onCalendar: { tsOpenCalendar() })
            } content: {
                TSNaploReveal { shown in
                    VStack(alignment: .leading, spacing: TS.gapL) {
                        if let env {
                            tsSections(env, shown: shown, proxy: proxy)
                        } else {
                            tsLoading.tsRise(0, shown: shown)
                            hetedRow.tsRise(1, shown: shown)
                        }
                    }
                    .padding(.horizontal, TS.margin)
                    .padding(.top, TS.gap)
                }
            }
            .scrollDismissesKeyboard(.interactively)   // as the old page: the journal field's keyboard follows the scroll
            #if DEBUG
            // Simulator review: `-naploScroll manual|auto|heted|journal` (the folds open on their own for it).
            .task {
                guard let to = UserDefaults.standard.string(forKey: "naploScroll") else { return }
                try? await Task.sleep(for: .milliseconds(900))
                proxy.scrollTo(to, anchor: .top)
            }
            #endif
        }
    }

    // MARK: - Sections

    @ViewBuilder
    func tsSections(_ env: RitmusEnvironment, shown: Bool, proxy: ScrollViewProxy) -> some View {
        let d = day(env)
        let isToday = d == env.today
        let ledger = env.ledger.ledger(for: d)
        let brief = isToday ? morning?.brief : pastBrief
        let review = isToday ? nil : dayReviews?.review(for: d)
        let averages = NaploDayAverages.build(
            day: ledger.checkIns,
            previous: NaploDayAverages.previousDays(d).map { env.ledger.ledger(for: $0).checkIns })
        let write: () -> Void = {
            proxy.scrollTo("journal", anchor: .center)
            typing = true
        }

        if !env.online {
            // stale / offline: one quiet line under the header
            Label("Nincs net — amit most írsz, a telefonon marad, és elküldöm, amint lesz.", systemImage: "wifi.slash")
                .font(TSType.small).foregroundStyle(TS.ink2)
                .fixedSize(horizontal: false, vertical: true)
                .tsRise(0, shown: shown)
        }

        // Glance — the day's four moments and the one thing still open
        TSNaploGlance(
            moments: DayFour.build(date: d, today: env.today, checkIns: ledger.checkIns, closed: ledger.close != nil,
                                   now: BoopClock.now(), calendar: env.calendar),
            calendar: env.calendar, checkIns: ledger.checkIns, isToday: isToday,
            atlasLine: tsCloseLine(env, day: d, ledger: ledger),
            detail: { c in
                AnyView(VKCheckInDetail(heading: "\(CheckinDone.slotName(c.slot).uppercased()) · \(CheckinFlow.clock(c.capturedAt, env.calendar))",
                                        pending: env.showsPending(c, date: d), answers: CheckinDone.answers(c), note: c.note,
                                        snapshot: CheckinDone.figures(c)))
            },
            onNow: { slot in openPick(.cover(slot == "20:00" ? .este : .checkin)) },
            onCatchUp: { slot in catchUpCover = NaploFourCover(date: d, slot: slot) },
            onNew: isToday ? { openPick(.cover(.checkin)) } : nil,
            onWrite: isToday ? write : nil)
        .tsRise(0, shown: shown)

        // Atlas a napról — a past day, where the host showed „Boop a napról"
        if let review {
            TSNaploReview(review: review).tsRise(1, shown: shown)
        }

        // Bejegyzések — the day's lines (Hozzáírás / Másik napra open the shell's journal sheet, as before)
        TSNaploJournal(lines: ledger.journal, calendar: env.calendar, draft: $draft, typing: $typing,
                       saving: saving, problem: journalProblem, isToday: isToday,
                       onSave: { Task { await saveJournal(env) } }, onLonger: { openPick(.quick(.journal)) })
            .id("journal")
            .tsRise(2, shown: shown)

        // A napod átlaga — hidden when no check-in answered energy, mood, stress or body that day (as before)
        if !averages.isEmpty {
            TSNaploAverages(items: averages).tsRise(3, shown: shown)
        }

        // Deep dive — the long tails fold, A heted last
        VStack(alignment: .leading, spacing: TS.gap) {
            TSWaterline()
            TSNaploFold(isToday ? "Kézi rögzítés" : "Kézi rögzítés · ezen a napon", startOpen: Self.tsStartsOpen("manual")) {
                VStack(alignment: .leading, spacing: 4) { tsManualRows(env, day: d, isToday: isToday) }
            }
            .id("manual")
            TSWaterline()
            TSNaploFold("Automatikus", startOpen: Self.tsStartsOpen("auto")) {
                VStack(alignment: .leading, spacing: 4) { tsAutoRows(env, day: d, brief: brief?.date == d ? brief : nil) }
            }
            .id("auto")
            hetedRow.padding(.top, 8)
        }
        .tsRise(4, shown: shown)
    }

    // MARK: - Kézi rögzítés

    @ViewBuilder
    func tsManualRows(_ env: RitmusEnvironment, day d: String, isToday: Bool) -> some View {
        let _ = env.marksTick   // redraw on every tap and server read (audit T9)
        let counts = env.dayMarks.counts(day: d)
        let water = etel.day.map { (ml: Int($0.consumed.water.rounded()), target: Int($0.targets.water.rounded())) }
        let canWrite = Self.markWritable(d, today: env.today)
        let addWater: () -> Void = { Task { markNote = await etel.addWater(200) } }

        if etel.dayProblem != nil {
            TSProblem("Most nem érem el az étel-adataidat", line: "A víz és a kaja-pontszám ezért hiányzik.",
                      retry: { Task { await loadFood() } })
                .padding(.bottom, 6)
        }

        TSNaploLine(icon: "drop", tint: TS.skyText, title: "Víz",
                    value: water.map { w in w.target > 0 ? "\(naploWater(w.ml)) / \(naploWater(w.target))" : naploWater(w.ml) }
                        ?? (etel.dayProblem != nil ? "most nem elérhető" : "–"),
                    spoken: water.map { "Víz: \(naploWater($0.ml))" + ($0.target > 0 ? ", a cél \(naploWater($0.target))" : "") }
                        ?? "Víz: nincs adat",
                    actions: water == nil ? [] : [TSNaploAction(name: "Két deci víz hozzáadása", run: addWater)]) {
            if water != nil {
                TSChip("+2 dl", on: false, action: addWater)
                    .accessibilityLabel("Két deci víz hozzáadása")
            }
        }
        tsMarkRow(env, .caffeine, day: d, count: counts[.caffeine], canWrite: canWrite)
        tsMarkRow(env, .alcohol, day: d, count: counts[.alcohol], canWrite: canWrite)
        if isToday {
            TSNaploLine(icon: "pills", tint: TS.sageText, title: "Kiegészítők", value: "mai adagok",
                        spoken: "Kiegészítők. Megnyitja a mai adagokat.",
                        onTap: { openPick(.quick(.supplements)) }) { EmptyView() }
        }
        TSNaploLine(icon: "figure.run", tint: TS.sageText, title: "Sport rögzítése", value: nil,
                    spoken: "Sport rögzítése", hint: "Megnyitja a sport rögzítését",
                    onTap: { openPick(.quick(.sport)) }) { EmptyView() }
        if let markNote {
            Text(markNote).font(TSType.small).foregroundStyle(TS.ink2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.updatesFrequently)
        }
    }

    func tsMarkRow(_ env: RitmusEnvironment, _ kind: DayMarkKind, day d: String, count: Int?, canWrite: Bool) -> some View {
        let (icon, tint, title, unit, one): (String, Color, String, String, String) = switch kind {
        case .caffeine: ("cup.and.heat.waves", TS.ochreText, "Koffein", "csésze", "Egy csésze")
        case .alcohol: ("wineglass", TS.blushText, "Alkohol", "ital", "Egy ital")
        }
        let c = count ?? 0
        let plus: () -> Void = { Task { await mark(env, kind, delta: 1, day: d) } }
        let minus: () -> Void = { Task { await mark(env, kind, delta: -1, day: d) } }
        var actions: [TSNaploAction] = []
        if canWrite {
            actions.append(TSNaploAction(name: "\(one) hozzáadása", run: plus))
            if c > 0 { actions.append(TSNaploAction(name: "\(one) levonása", run: minus)) }
        }
        return TSNaploLine(icon: icon, tint: tint, title: title, value: count.map { "\($0) \(unit)" } ?? "– \(unit)",
                           spoken: "\(title): \(c) \(unit)", actions: actions) {
            if canWrite {
                TSNaploStepper(count: c, minusLabel: "\(one) levonása", plusLabel: "\(one) hozzáadása",
                               onMinus: minus, onPlus: plus)
            }
        }
    }

    // MARK: - Automatikus

    @ViewBuilder
    func tsAutoRows(_ env: RitmusEnvironment, day d: String, brief: Brief?) -> some View {
        let n = numbers(env, day: d, brief: brief)
        let loading = brief == nil
        TSNaploLine(icon: "figure.walk", tint: TS.stoneText, title: "Lépés",
                    value: n.steps.map { "\(naploGrouped($0)) / \(naploGrouped(n.stepsGoal))" } ?? (loading ? "–" : "nincs adat"),
                    spoken: n.steps.map { "Lépés: \($0), a cél \(n.stepsGoal)" } ?? "Lépés: nincs adat") {
            if let steps = n.steps { tsTarn(Double(steps) / Double(max(n.stepsGoal, 1)), tint: TS.stone) }
        }
        TSNaploLine(icon: "dumbbell", tint: TS.stoneText, title: "Edzés",
                    value: n.edzes.map { "\($0) perc" } ?? (brief?.day.session.map { _ in "tervezett" } ?? "0 perc"),
                    spoken: "Edzés: " + (n.edzes.map { "\($0) perc" } ?? "nincs kész edzés"),
                    hint: "Átvált az Edzés oldalra", onTap: { onTab(.edzes) }) { EmptyView() }
        TSNaploLine(icon: "heart", tint: TS.sageText, title: "Kardió",
                    value: n.kardio.map { "\($0) perc" } ?? "0 perc",
                    spoken: "Kardió: \(n.kardio ?? 0) perc") { EmptyView() }
        tsStressRow(n.stress)
        TSNaploLine(icon: "fork.knife", tint: TS.ochreText, title: "Kaja-pontszám",
                    value: n.kaja.map { "\($0) / 100" }
                        ?? (kaja?.locked == true ? "még zárva" : (etel.day != nil || etel.dayProblem != nil ? "nincs pontszám" : "–")),
                    spoken: n.kaja.map { "Kaja-pontszám: \($0) a százból" } ?? "Kaja-pontszám: nincs még") {
            if let score = n.kaja { tsTarn(Double(score) / 100, tint: TS.ochre) }
        }
    }

    func tsStressRow(_ s: NaploNumbers.Stress?) -> some View {
        let word: String? = s.flatMap { s in
            switch s.tone {
            case .worse: "magasabb a szokottnál"
            case .better: "alacsonyabb a szokottnál"
            case .neutral: s.baseline == nil ? nil : "a szokott szinten"
            }
        }
        let tone: Color = switch s?.tone { case .worse: TS.blushText; case .better: TS.sageText; default: TS.ink2 }
        let value = s.map { s in ["\(s.value) / 10", word].compactMap { $0 }.joined(separator: " · ") } ?? "nincs bejelentkezés"
        return TSNaploLine(icon: "waveform.path.ecg", tint: TS.blushText, title: "Stressz", value: value, valueTint: tone,
                           spoken: "Stressz: " + (s.map { "\($0.value) a tízből" + (word.map { ", \($0)" } ?? "") }
                                                  ?? "nincs bejelentkezés")) { EmptyView() }
    }

    /// A small tarn instead of the old ring: how far toward the goal (0…1). The row says the numbers.
    func tsTarn(_ fraction: Double, tint: Color) -> some View {
        TSDepthGauge(value: min(max(fraction, 0), 1), tint: tint, rings: 3, seed: 1.2, size: 38) { EmptyView() }
            .accessibilityHidden(true)
    }

    // MARK: - Header, states, helpers

    /// The week's marks from the ledger the old strip read: a closed day is checked, a day with a check-in, a
    /// journal line or the close has a dot.
    func tsMarks(_ env: RitmusEnvironment) -> [String: TSDayMark] {
        var marks: [String: TSDayMark] = [:]
        for day in TSDay.shared.week() where !day.isFuture {
            let ledger = env.ledger.ledger(for: day.id)
            if ledger.close != nil { marks[day.id] = .check }
            else if NaploWeek.hasEntry(ledger) { marks[day.id] = .dot }
        }
        return marks
    }

    /// Atlas's sentence about the closed day, as the evening close shows it — already on the phone, never fetched here.
    func tsCloseLine(_ env: RitmusEnvironment, day d: String, ledger: DayLedger) -> String? {
        guard let line = env.closeLines[d] ?? ledger.close?.boopLine,
              !line.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return line
    }

    /// The host's calendar sheet (it needs the ritmus environment, as before).
    func tsOpenCalendar() {
        if env != nil { calendarOpen = true }
    }

    var tsLoading: some View {
        TSSkeleton("Napló") {
            VStack(alignment: .leading, spacing: TS.gap) {
                TSBone(height: 230, radius: TS.rCard)
                TSBone(180, height: 22)
                TSBone(height: 72, radius: TS.rInner)
                TSBone(height: 52, radius: TS.rInner)
                TSBone(height: 52, radius: TS.rInner)
            }
        }
    }

    /// DEBUG review: `-naploScroll manual|auto` opens that fold so the scroll lands on its rows.
    static func tsStartsOpen(_ id: String) -> Bool {
        #if DEBUG
        return UserDefaults.standard.string(forKey: "naploScroll") == id
        #else
        return false
        #endif
    }
}
