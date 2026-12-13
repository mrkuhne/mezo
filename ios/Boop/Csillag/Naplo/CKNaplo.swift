import SwiftUI
import BoopCore
import BoopDesign

// **Napló in the Csillagkép look** (`mezo-r36n9.436`). One question — „Hogy vagyok, mi történt velem?" — in three
// depths: the day's four check-ins as a path and the next thing to do (glance); the day's averages, what was logged
// by hand, the journal and the automatic numbers (explore); the shipped covers and sheets behind every tap (deep).
// A face only: every value, write and route is `NaploPage`'s own.

extension NaploPage {
    private var ckShown: Date { env.flatMap { CKWeek.date(day($0)) } ?? Date() }

    var ckFace: some View {
        CKPage(tab: .naplo, dateLine: CKWeek.shortLine(ckShown), active: ckActive, onCompactTap: { calendarOpen = true }) {
            CKHeader(page: "Napló", dateLine: CKWeek.dateLine(ckShown), days: ckDays, hue: CK.rose,
                     onCalendar: { if env != nil { calendarOpen = true } },
                     onPick: pick,
                     onWeek: { step in pick(CKWeek.ymd(CKWeek.shifted(ckShown, weeks: step))) },
                     onToday: selected == nil ? nil : { if let env { pick(env.today) } },
                     actions: [])
        } content: {
            VStack(alignment: .leading, spacing: CK.section) {
                if let env {
                    ckContent(env)
                } else {
                    CKNaploLoading()
                }
            }
            .padding(.horizontal, CK.margin)
            .padding(.top, 14)
        }
        .scrollDismissesKeyboard(.interactively)
        .onChange(of: ckDay?.ymd, initial: true) { _, shared in
            guard let env else { return }
            let want = shared ?? env.today
            if want != day(env) { pick(want) }
        }
        .onChange(of: selected) { _, d in if let env { ckDay?.share(d, today: env.today) } }
    }

    /// The shared strip: a dot under each day that holds a check-in, an evening close or a journal line.
    private var ckDays: [CKWeekDay] {
        guard let env else { return CKWeek.days(selected: Date()) }
        return CKWeek.days(selected: ckShown,
                           dot: { NaploWeek.hasEntry(env.ledger.ledger(for: $0)) },
                           word: { NaploWeek.hasEntry(env.ledger.ledger(for: $0)) ? "van bejegyzés" : nil })
    }

    // MARK: sections

    @ViewBuilder private func ckContent(_ env: RitmusEnvironment) -> some View {
        let d = day(env)
        let isToday = d == env.today
        let ledger = env.ledger.ledger(for: d)
        let brief = isToday ? morning?.brief : pastBrief

        CKFourPath(
            moments: DayFour.build(date: d, today: env.today, checkIns: ledger.checkIns, closed: ledger.close != nil,
                                   now: BoopClock.now(), calendar: env.calendar),
            calendar: env.calendar, checkIns: ledger.checkIns,
            detail: { c in
                CKCheckInDetail(heading: "\(CheckinDone.slotName(c.slot)) · \(CheckinFlow.clock(c.capturedAt, env.calendar))",
                                pending: env.showsPending(c, date: d), answers: CheckinDone.answers(c), note: c.note,
                                snapshot: CheckinDone.figures(c))
            },
            onNow: { slot in openPick(.cover(slot == "20:00" ? .este : .checkin)) },
            onCatchUp: { slot in catchUpCover = NaploFourCover(date: d, slot: slot) },
            onNew: isToday ? { openPick(.cover(.checkin)) } : nil)

        // „Atlas a napról": a past day starts with the written review, when there is one
        if !isToday, let review = dayReviews?.review(for: d) { CKNaploReview(review: review) }

        CKNaploAverages(items: NaploDayAverages.build(
            day: ledger.checkIns,
            previous: NaploDayAverages.previousDays(d).map { env.ledger.ledger(for: $0).checkIns }))

        if let aHeted { CKHetedRow(store: aHeted, onOpen: onHeted) }

        VStack(alignment: .leading, spacing: 14) {
            CKSectionHead(isToday ? "Kézi rögzítés" : "Kézi rögzítés · ezen a napon")
            ckManual(env, day: d, isToday: isToday)
        }

        VStack(alignment: .leading, spacing: 14) {
            CKSectionHead(isToday ? "Mai bejegyzések" : "Bejegyzések")
            CKJournal(lines: ledger.journal, calendar: env.calendar, draft: $draft, typing: $typing, saving: saving,
                      problem: journalProblem, onSave: { Task { await saveJournal(env) } },
                      onLonger: { openPick(.quick(.journal)) }, isToday: isToday)
        }

        VStack(alignment: .leading, spacing: 14) {
            CKSectionHead("Automatikus", detail: "az órádból és a rögzítéseidből")
            ckAuto(env, day: d, brief: brief?.date == d ? brief : nil)
        }
    }

    @ViewBuilder private func ckManual(_ env: RitmusEnvironment, day d: String, isToday: Bool) -> some View {
        let _ = env.marksTick   // redraw on every tap and server read
        let counts = env.dayMarks.counts(day: d)
        let water = etel.day.map { (ml: Int($0.consumed.water.rounded()), target: Int($0.targets.water.rounded())) }
        let canWrite = Self.markWritable(d, today: env.today)
        VStack(spacing: 0) {
            CKLogRow(symbol: "drop", hue: CK.sky, title: "Víz",
                     value: water.map { w in w.target > 0 ? "\(naploWater(w.ml)) / \(naploWater(w.target))" : naploWater(w.ml) }
                        ?? (etel.dayProblem != nil ? "most nem elérhető" : "–"),
                     meter: water.flatMap { $0.target > 0 ? Double($0.ml) / Double($0.target) : nil },
                     accessory: water == nil ? .none : .add("+2 dl", spoken: "Két deci víz hozzáadása") {
                         Task { markNote = await etel.addWater(200) }
                     },
                     spoken: water.map { "Víz: \(naploWater($0.ml))" + ($0.target > 0 ? ", a cél \(naploWater($0.target))" : "") } ?? "Víz: nincs adat")
            ckRule
            ckMark(env, .caffeine, day: d, count: counts[.caffeine], canWrite: canWrite)
            ckRule
            ckMark(env, .alcohol, day: d, count: counts[.alcohol], canWrite: canWrite)
            if isToday {
                ckRule
                CKLogRow(symbol: "pills", hue: CK.mint, title: "Kiegészítők", value: "mai adagok", accessory: .arrow,
                         spoken: "Kiegészítők. Megnyitja a mai adagokat.") { openPick(.quick(.supplements)) }
            }
            ckRule
            CKLogRow(symbol: "figure.run", hue: CK.amber, title: "Sport rögzítése", value: nil, accessory: .arrow,
                     spoken: "Sport rögzítése") { openPick(.quick(.sport)) }
        }
        .ckPanel()
        if let markNote {
            Text(markNote).font(.footnote).foregroundStyle(CK.ink3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.updatesFrequently)
        }
    }

    private var ckRule: some View { Rectangle().fill(CK.hairline).frame(height: 1).padding(.leading, 56) }

    private func ckMark(_ env: RitmusEnvironment, _ kind: DayMarkKind, day d: String, count: Int?, canWrite: Bool) -> some View {
        let (symbol, hue, title, unit, one): (String, Color, String, String, String) = switch kind {
        case .caffeine: ("cup.and.heat.waves", CK.gold, "Koffein", "csésze", "Egy csésze")
        case .alcohol: ("wineglass", CK.rose, "Alkohol", "ital", "Egy ital")
        }
        let c = count ?? 0
        return CKLogRow(symbol: symbol, hue: hue, title: title, value: count.map { "\($0) \(unit)" } ?? "– \(unit)",
                        dim: count == nil,
                        accessory: canWrite ? .stepper(minus: c > 0 ? { Task { await mark(env, kind, delta: -1, day: d) } } : nil,
                                                       plus: { Task { await mark(env, kind, delta: 1, day: d) } },
                                                       plusLabel: "\(one) hozzáadása", minusLabel: "\(one) levonása")
                                            : .none,
                        spoken: "\(title): \(c) \(unit)")
    }

    @ViewBuilder private func ckAuto(_ env: RitmusEnvironment, day d: String, brief: Brief?) -> some View {
        let n = numbers(env, day: d, brief: brief)
        let loading = brief == nil
        VStack(spacing: 0) {
            CKLogRow(symbol: "figure.walk", hue: CK.amber, title: "Lépés",
                     value: n.steps.map { "\(naploGrouped($0)) / \(naploGrouped(n.stepsGoal))" } ?? (loading ? "–" : "nincs adat"),
                     meter: n.steps.map { Double($0) / Double(max(n.stepsGoal, 1)) },
                     spoken: n.steps.map { "Lépés: \($0), a cél \(n.stepsGoal)" } ?? "Lépés: nincs adat")
            ckRule
            CKLogRow(symbol: "dumbbell", hue: CK.amber, title: "Edzés",
                     value: n.edzes.map { "\($0) perc" } ?? (brief?.day.session.map { _ in "tervezett" } ?? "0 perc"),
                     dim: n.edzes == nil, accessory: .arrow,
                     spoken: "Edzés: " + (n.edzes.map { "\($0) perc" } ?? "nincs kész edzés")) { onTab(.edzes) }
            ckRule
            CKLogRow(symbol: "heart", hue: CK.rose, title: "Kardió",
                     value: n.kardio.map { "\($0) perc" } ?? "0 perc", dim: n.kardio == nil,
                     spoken: "Kardió: \(n.kardio ?? 0) perc")
            ckRule
            ckStress(n.stress)
            ckRule
            CKLogRow(symbol: "fork.knife", hue: CK.gold, title: "Étel-pontszám",
                     value: n.kaja.map { "\($0) / 100" } ?? (kaja?.locked == true ? "még zárva" : (etel.day != nil || etel.dayProblem != nil ? "nincs pontszám" : "–")),
                     dim: n.kaja == nil,
                     meter: n.kaja.map { Double($0) / 100 },
                     spoken: n.kaja.map { "Étel-pontszám: \($0) a százból" } ?? "Étel-pontszám: nincs még")
        }
        .ckPanel()
    }

    private func ckStress(_ s: NaploNumbers.Stress?) -> some View {
        let word: String? = s.flatMap { s in
            switch s.tone {
            case .worse: "magasabb a szokottnál"
            case .better: "alacsonyabb a szokottnál"
            case .neutral: s.baseline == nil ? nil : "a szokott szinten"
            }
        }
        let tone: Color? = switch s?.tone { case .worse: CK.rose; case .better: CK.mint; default: nil }
        let value = s.map { s in ["\(s.value) / 10", word].compactMap { $0 }.joined(separator: " · ") } ?? "nincs bejelentkezés"
        return CKLogRow(symbol: "waveform.path.ecg", hue: CK.rose, title: "Stressz", value: value, dim: s == nil, tone: tone,
                        spoken: "Stressz: " + (s.map { "\($0.value) a tízből" + (word.map { ", \($0)" } ?? "") } ?? "nincs bejelentkezés"))
    }
}

// MARK: - the day's four check-ins as a path

/// The hero: how many of the four are done, which one is open, the four as nodes on one line (done = lit with its
/// time and energy, now = a glowing ring, ahead = hollow with when it opens, missed = dashed with „Pótlom"), the
/// tapped one's answers under the line, and the one action. Same inputs as the shipped `NaploFourScene`.
private struct CKFourPath<Detail: View>: View {
    let moments: [DayFour.Moment]
    let calendar: Calendar
    let checkIns: [LedgerCheckIn]
    let detail: (LedgerCheckIn) -> Detail
    let onNow: (String) -> Void
    let onCatchUp: (String) -> Void
    var onNew: (() -> Void)?
    @State private var selected: String?
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dynamicTypeSize) private var typeSize

    private func isDone(_ m: DayFour.Moment) -> Bool { if case .done = m.state { true } else { false } }
    private var done: Int { moments.filter(isDone).count }
    private var open: DayFour.Moment? { moments.first { $0.state == .now } }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(done)").font(.ckDisplay(64, .light, relativeTo: .largeTitle)).foregroundStyle(CK.ink)
                        .contentTransition(.numericText())
                    Text("/ 4 bejelentkezés kész").font(.title3).foregroundStyle(CK.ink2)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                if let open {
                    Text("A \(open.title.lowercased())i bejelentkezés most nyitva").font(.ckDisplay(20, .regular, relativeTo: .headline))
                        .foregroundStyle(CK.ink).fixedSize(horizontal: false, vertical: true)
                }
            }

            let cols = typeSize.isAccessibilitySize ? 2 : 4
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0, alignment: .top), count: cols), spacing: 18) {
                ForEach(Array(moments.enumerated()), id: \.element.id) { i, m in step(m, i, cols: cols) }
            }

            if let slot = selected, let c = checkIns.filter({ $0.slot == slot }).max(by: { $0.capturedAt < $1.capturedAt }) {
                detail(c).transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
            } else if done > 0 {
                Text("Koppints egy kész bejelentkezésre a válaszaidért.").font(.footnote).foregroundStyle(CK.ink3)
            }

            if let open {
                Button { onNow(open.slot) } label: { Label("Most kitöltöm · \(open.title)", systemImage: "arrow.right") }
                    .buttonStyle(CKPrimaryButtonStyle())
                    .accessibilityHint("Elindítja a \(open.title.lowercased())i bejelentkezést")
            } else if let onNew {
                Button(action: onNew) { Label("Új bejelentkezés", systemImage: "plus") }
                    .buttonStyle(CKSecondaryButtonStyle())
            }
        }
        .animation(CK.motion(CK.component, reduce: reduce), value: selected)
    }

    private func node(_ m: DayFour.Moment) -> CKNode.State {
        switch m.state { case .done: .done; case .now: .now; case .missed: .missed; case .upcoming: .planned }
    }

    @ViewBuilder private func step(_ m: DayFour.Moment, _ i: Int, cols: Int) -> some View {
        let first = i % cols == 0, last = i % cols == cols - 1 || i == moments.count - 1
        let before = !first, after = !last
        let litBefore = before && isDone(moments[i - 1]) && (isDone(m) || m.state == .now)
        let litAfter = after && isDone(m) && (isDone(moments[i + 1]) || moments[i + 1].state == .now)
        VStack(spacing: 8) {
            CKPathStep(state: node(m), hue: CK.rose, before: before, after: after, litBefore: litBefore, litAfter: litAfter,
                       selected: selected == m.slot)
            Text(m.title).font(.subheadline.weight(.medium)).foregroundStyle(CK.ink)
            switch m.state {
            case .done(let time, let energy):
                VStack(spacing: 1) {
                    Text(naploTime(time, calendar: calendar)).font(.ckFixed(12)).foregroundStyle(CK.ink2)
                    if let energy { Text("energia \(energy)").font(.caption2).foregroundStyle(CK.ink3) }
                }
            case .missed(let catchUp):
                Text("kimaradt").font(.caption).foregroundStyle(CK.ink3)
                if catchUp {
                    Button("Pótlom") { onCatchUp(m.slot) }.buttonStyle(CKSecondaryButtonStyle(compact: true))
                }
            case .now:
                Text("most").font(.caption.weight(.semibold)).foregroundStyle(CK.rose)
            case .upcoming(let when):
                Text(when).font(.caption).foregroundStyle(CK.ink3).multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: CK.hit)
        .contentShape(Rectangle())
        .onTapGesture { if isDone(m) { selected = selected == m.slot ? nil : m.slot } }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(spoken(m))
        .accessibilityAddTraits(isDone(m) ? .isButton : [])
        .accessibilityHint(isDone(m) ? "Megmutatja a válaszaidat" : "")
    }

    private func spoken(_ m: DayFour.Moment) -> String {
        switch m.state {
        case .done(let time, let energy):
            "\(m.title): kész \(naploTime(time, calendar: calendar))-kor" + (energy.map { ", energia \($0)" } ?? "")
        case .missed(let catchUp): "\(m.title): kimaradt" + (catchUp ? ", pótolható" : "")
        case .now: "\(m.title): most kitölthető"
        case .upcoming(let when): "\(m.title): \(when)"
        }
    }
}

// MARK: - Atlas a napról (a past day's written review)

private struct CKNaploReview: View {
    let review: DayReview
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                CKAtlasMark(size: 15)
                Text("Atlas a napról").ckLabel(CK.ink2).accessibilityAddTraits(.isHeader)
            }
            if !review.chips.isEmpty {
                NapErtekelesFlow(spacing: 8) {
                    ForEach(review.chips, id: \.self) { chip in
                        CKStatus(chip.label, tone: chip.tone == .good ? .good : chip.tone == .watch ? .watch : .plain)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel(review.chips.map(\.label).joined(separator: ", "))
            }
            Text(review.good).font(.body).lineSpacing(3).foregroundStyle(CK.ink).fixedSize(horizontal: false, vertical: true)
            if let next = review.next {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Másnapra").ckLabel()
                    Text(next).font(.body).lineSpacing(3).foregroundStyle(CK.ink).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ckPanel(.lit, glow: CK.violet)
    }
}

// MARK: - the day's averages

/// „A napod átlaga": one line per answer — its name, the four moments as a small curve, the day's average and how it
/// stands against the week.
private struct CKNaploAverages: View {
    let items: [NaploDayAverage]

    private func hue(_ id: String) -> Color {
        switch id { case "energy": CK.amber; case "mood": CK.gold; case "stress": CK.rose; default: CK.mint }
    }

    var body: some View {
        if items.contains(where: { $0.day != nil }) {
            VStack(alignment: .leading, spacing: 14) {
                CKSectionHead("A napod átlaga", detail: "a heti átlagodhoz mérve")
                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { i, a in
                        if i > 0 { Rectangle().fill(CK.hairline).frame(height: 1).padding(.leading, 16) }
                        row(a)
                    }
                }
                .ckPanel()
            }
        }
    }

    private func row(_ a: NaploDayAverage) -> some View {
        let versus = a.versusWeek
        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(a.title).font(.body).foregroundStyle(CK.ink)
                if let versus {
                    Text(versus.text).font(.caption).foregroundStyle(versus.good ? CK.ink2 : CK.amber)
                        .fixedSize(horizontal: false, vertical: true)
                } else if a.day == nil {
                    Text("ma még nincs válasz").font(.caption).foregroundStyle(CK.ink3)
                }
            }
            Spacer(minLength: 6)
            CKSpark(values: a.moments.map { $0.map(Double.init) }, hue: hue(a.id), fill: false)
                .frame(width: 74, height: 30)
                .accessibilityHidden(true)
            Text(a.day.map(naploOneDecimal) ?? "–").font(.ckFixed(22, .regular)).foregroundStyle(a.day == nil ? CK.ink3 : CK.ink)
                .frame(minWidth: 44, alignment: .trailing)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .frame(minHeight: 60)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(a.title): " + (a.day.map { "a napi átlag \(naploOneDecimal($0))" } ?? "ma még nincs válasz") + (versus.map { ", \($0.text)" } ?? ""))
    }
}

// MARK: - A heted

private struct CKHetedRow: View {
    let store: AHetedStore
    let onOpen: () -> Void
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?

    var body: some View {
        let steps = store.steps(hasHeti: ahHasHeti(store, testadatok))
        let done = store.done(hasHeti: ahHasHeti(store, testadatok))
        Button(action: onOpen) {
            HStack(spacing: 14) {
                CKOrbit(value: steps > 0 ? Double(store.isDone ? steps : done) / Double(steps) : nil, hue: CK.violet, line: 3) {
                    Text(store.isDone ? "kész" : steps > 0 ? "\(done)/\(steps)" : "").font(.ckFixed(11, .medium)).foregroundStyle(CK.ink)
                }
                .frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text("A heted · " + store.range).font(.body.weight(.medium)).foregroundStyle(CK.ink)
                    Text(store.current?.memoir?.title ?? (store.isDone ? "Lezártad a hetet" : "A múlt heted egy helyen"))
                        .font(.footnote).foregroundStyle(CK.ink2).lineLimit(2).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(CK.ink3)
            }
            .padding(16)
            .ckPanel()
        }
        .buttonStyle(CKPressStyle())
        .vkZoomSource(ShellPage.aHeted, radius: 22)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Megnyitja a heted")
    }
}

// MARK: - one logged line

enum CKLogAccessory {
    case none, arrow
    case add(String, spoken: String, action: () -> Void)
    case stepper(minus: (() -> Void)?, plus: () -> Void, plusLabel: String, minusLabel: String)
}

/// A line of the day's log: a thin glyph in its hue, the name, the value (with an optional meter under the pair)
/// and one control. Rows sit in one panel, divided by hairlines.
struct CKLogRow: View {
    let symbol: String
    let hue: Color
    let title: String
    let value: String?
    var dim = false
    var tone: Color?
    var meter: Double?
    var accessory: CKLogAccessory = .none
    var spoken: String?
    var onTap: (() -> Void)?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let content = HStack(spacing: 12) {
            Image(systemName: symbol).font(.body.weight(.light)).foregroundStyle(hue).frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 3) { titleText; valueText }
                } else {
                    HStack(alignment: .firstTextBaseline) { titleText; Spacer(minLength: 8); valueText }
                }
                if let meter { CKMeter(value: meter, hue: hue, height: 3) }
            }
            control
        }
        .padding(.leading, 16).padding(.trailing, 12).padding(.vertical, 10)
        .frame(minHeight: 56)
        .contentShape(Rectangle())

        Group {
            if let onTap { Button(action: onTap) { content }.buttonStyle(CKPressStyle()) } else { content }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken ?? [title, value].compactMap { $0 }.joined(separator: ": "))
        .accessibilityAddTraits(onTap == nil ? [] : .isButton)
        .accessibilityActions { actions }
    }

    private var titleText: some View { Text(title).font(.body).foregroundStyle(CK.ink) }

    @ViewBuilder private var valueText: some View {
        if let value {
            Text(value).font(.subheadline).monospacedDigit().foregroundStyle(tone ?? (dim ? CK.ink3 : CK.ink2))
                .multilineTextAlignment(.trailing)
        }
    }

    @ViewBuilder private var control: some View {
        switch accessory {
        case .none: EmptyView()
        case .arrow: Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(CK.ink3)
        case .add(let label, _, let action):
            Button(label, action: action).buttonStyle(CKSecondaryButtonStyle(compact: true))
        case .stepper(let minus, let plus, _, _):
            HStack(spacing: 4) {
                round("minus", enabled: minus != nil) { minus?() }
                round("plus", enabled: true, action: plus)
            }
        }
    }

    private func round(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.footnote.weight(.semibold)).foregroundStyle(enabled ? CK.ink : CK.ink3)
                .frame(width: 34, height: 34).background(CK.track, in: .circle)
                .frame(width: CK.hit, height: CK.hit).contentShape(Rectangle())
        }
        .buttonStyle(CKPressStyle())
        .disabled(!enabled)
    }

    @ViewBuilder private var actions: some View {
        switch accessory {
        case .add(_, let spoken, let action): Button(spoken, action: action)
        case .stepper(let minus, let plus, let plusLabel, let minusLabel):
            Button(plusLabel, action: plus)
            if let minus { Button(minusLabel, action: minus) }
        default: EmptyView()
        }
    }
}

// MARK: - the journal (the page's own data entry)

/// Write a line about the day, right on the page: the field, „Mentés", a longer entry for another day, and the day's
/// lines under it with their time. Same inputs as the shipped `NaploJournalCard`.
private struct CKJournal: View {
    let lines: [LedgerJournal]
    let calendar: Calendar
    @Binding var draft: String
    var typing: FocusState<Bool>.Binding
    let saving: Bool
    let problem: String?
    let onSave: () -> Void
    let onLonger: () -> Void
    var isToday = true

    private var shown: [LedgerJournal] {
        lines.filter { !($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .sorted { $0.capturedAt > $1.capturedAt }
    }
    private var words: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if isToday {
                TextField("", text: $draft, prompt: Text("Mi történt ma?").foregroundStyle(CK.ink3), axis: .vertical)
                    .lineLimit(2...6)
                    .font(.body).foregroundStyle(CK.ink)
                    .focused(typing)
                    .padding(14)
                    .background(CK.track, in: .rect(cornerRadius: 14, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(typing.wrappedValue ? CK.cyan.opacity(0.7) : .clear, lineWidth: 1)
                    }
                    .accessibilityLabel("Napló sor")
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { actions }
                    VStack(alignment: .leading, spacing: 10) { actions }
                }
            } else {
                Button(action: onLonger) { Label("Hozzáírás", systemImage: "square.and.pencil") }
                    .buttonStyle(CKSecondaryButtonStyle())
            }
            if let problem { Text(problem).font(.footnote).foregroundStyle(CK.rose) }
            if shown.isEmpty {
                Text(isToday ? "Ma még nincs napló-sor." : "Erre a napra nincs napló-sor.").font(.footnote).foregroundStyle(CK.ink3)
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(shown) { line in row(line) }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ckPanel()
    }

    @ViewBuilder private var actions: some View {
        if words.isEmpty {
            Button(action: onSave) { Label("Mentés", systemImage: "checkmark") }
                .buttonStyle(CKSecondaryButtonStyle()).disabled(true).opacity(0.5)
        } else {
            Button(action: onSave) { Label(saving ? "Mentés…" : "Mentés", systemImage: "checkmark") }
                .buttonStyle(CKPrimaryButtonStyle()).disabled(saving)
        }
        Button(action: onLonger) { Label("Másik napra", systemImage: "calendar") }
            .buttonStyle(CKSecondaryButtonStyle())
    }

    private func row(_ line: LedgerJournal) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(naploTime(line.capturedAt, calendar: calendar)).font(.ckFixed(12)).foregroundStyle(CK.ink3)
            Text(line.text ?? "").font(.body).foregroundStyle(CK.ink).lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if line.pending {
                Image(systemName: "icloud.slash").font(.footnote).foregroundStyle(CK.ink3)
                    .accessibilityLabel("Még nincs elküldve")
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - loading

private struct CKNaploLoading: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CK.section) {
            VStack(alignment: .leading, spacing: 12) { CKBone(width: 150, height: 44); CKBone(width: 230, height: 16) }
            HStack(spacing: 0) {
                ForEach(0..<4, id: \.self) { _ in
                    VStack(spacing: 10) { Circle().strokeBorder(CK.track, lineWidth: 1.5).frame(width: 16, height: 16); CKBone(width: 46, height: 10) }
                        .frame(maxWidth: .infinity)
                }
            }
            VStack(alignment: .leading, spacing: 14) { CKBone(width: 120); CKBone(height: 10); CKBone(height: 10); CKBone(width: 190, height: 10) }
                .padding(16).frame(maxWidth: .infinity, alignment: .leading).ckPanel()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Töltöm a naplót")
    }
}
