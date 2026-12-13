import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Horizont — Napló, „Mi történt velem, és mit rögzítettem?”
//
// Glance: the Csillagvizsgáló with the day's four moments (how many are in, the one open now). Explore: the four
// moments' scene, the day's averages, „A heted”, the manual rows, the journal, the day's numbers on one night panel.
// Every state, task, cover and write is `NaploPage`'s own (NaploPage.swift); this file is only its Horizont face.

extension NaploPage {
    @ViewBuilder var hzScroll: some View {
        let d = env.map(day) ?? HZDates.ymd(Date())
        let date = HZDates.date(d) ?? Date()
        HZPageScroll(title: "Napló", dateLine: HZDates.line(date), onCalendar: { calendarOpen = true }) {
            HZHeader(title: "Napló", dateLine: HZDates.line(date), isToday: env.map { d == $0.today } ?? true,
                     week: env.map { hzWeek($0, selected: d) }, hue: HZ.rose,
                     onPick: hzPick, onShift: { weeks in if let env { hzPick(NaploWeek.shift(d, weeks: weeks, today: env.today)) } },
                     onToday: { if let env { hzPick(env.today) } },
                     onCalendar: { calendarOpen = true }, onAccount: { hzOpenAccount() })
            if let env {
                hzContent(env, day: d)
            } else {
                HZSkeletonPanel(height: 280, surface: .night)
                HZSkeletonPanel(height: 140)
                hetedRow
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .onAppear(perform: hzAdoptSharedDay)
        .onChange(of: hzDay?.selected) { _, _ in hzAdoptSharedDay() }
        .onChange(of: env != nil) { _, _ in hzAdoptSharedDay() }
    }

    // MARK: - day

    func hzWeek(_ env: RitmusEnvironment, selected d: String) -> [VKWeekDay] {
        NaploWeek.days(today: env.today, selected: d) { NaploWeek.hasEntry(env.ledger.ledger(for: $0)) }.map { w in
            VKWeekDay(date: w.id, letter: w.letter, number: w.number, isToday: w.isToday, isSelected: w.isSelected,
                      mark: w.hasEntry ? .done : .none, accessibility: w.accessibility)
        }
    }

    func hzPick(_ ymd: String) {
        guard let env, ymd <= env.today else { return }   // Napló keeps what happened: no later day
        pick(ymd)
        hzDay?.set(ymd == env.today ? nil : ymd)
    }

    func hzAdoptSharedDay() {
        guard let env, let hzDay else { return }
        let want = hzDay.selected ?? env.today
        if want <= env.today, want != day(env) { pick(want) }
    }

    // MARK: - content

    @ViewBuilder func hzContent(_ env: RitmusEnvironment, day d: String) -> some View {
        let isToday = d == env.today
        let ledger = env.ledger.ledger(for: d)
        let brief = isToday ? morning?.brief : pastBrief
        let moments = DayFour.build(date: d, today: env.today, checkIns: ledger.checkIns, closed: ledger.close != nil,
                                    now: BoopClock.now(), calendar: env.calendar)
        hzHero(moments, isToday: isToday)
        if !isToday, let review = dayReviews?.review(for: d) {
            NapErtekelesCard(review: review)
        }
        NaploFourScene(
            moments: moments, calendar: env.calendar, checkIns: ledger.checkIns,
            detail: { c in
                AnyView(VKCheckInDetail(heading: "\(CheckinDone.slotName(c.slot).uppercased()) · \(CheckinFlow.clock(c.capturedAt, env.calendar))",
                                        pending: env.showsPending(c, date: d), answers: CheckinDone.answers(c), note: c.note,
                                        snapshot: CheckinDone.figures(c)))
            },
            onNow: { slot in openPick(.cover(slot == "20:00" ? .este : .checkin)) },
            onCatchUp: { slot in catchUpCover = NaploFourCover(date: d, slot: slot) },
            onNew: isToday ? { openPick(.cover(.checkin)) } : nil)
            .padding(.horizontal, -HZSpace.page)
        NaploAverageCarousel(items: NaploDayAverages.build(
            day: ledger.checkIns,
            previous: NaploDayAverages.previousDays(d).map { env.ledger.ledger(for: $0).checkIns }))
            .padding(.horizontal, -HZSpace.page)
        hetedRow

        hzNumbers(env, day: d, brief: brief?.date == d ? brief : nil)

        HZSectionHead(isToday ? "Kézi rögzítés" : "Kézi rögzítés · ezen a napon").padding(.horizontal, 4).padding(.top, HZSpace.s)
        manualRows(env, day: d, isToday: isToday)

        HZSectionHead(isToday ? "Mai bejegyzések" : "Bejegyzések").padding(.horizontal, 4).padding(.top, HZSpace.s)
        NaploJournalCard(lines: ledger.journal, calendar: env.calendar, draft: $draft, typing: $typing,
                         saving: saving, problem: journalProblem,
                         onSave: { Task { await saveJournal(env) } }, onLonger: { openPick(.quick(.journal)) },
                         isToday: isToday)
    }

    // MARK: - glance: the observatory and the day's four moments

    func hzHero(_ moments: [DayFour.Moment], isToday: Bool) -> some View {
        let done = moments.filter { if case .done = $0.state { true } else { false } }.count
        let open = moments.first { $0.state == .now }
        return HZWorldHero(world: .naplo, height: 330, scroll: hzChrome?.scrollY ?? 0) {
            VStack(alignment: .leading, spacing: 12) {
                HZLabel(isToday ? "Mai pillanatok" : "Aznapi pillanatok", color: .white.opacity(0.8))
                HZHeadline(done == 0 ? (isToday ? "Még üres nap" : "Nincs rögzítés") : "\(done) / \(moments.count) rögzítve",
                           font: HZFont.display)
                HStack(spacing: 10) {
                    ForEach(moments) { m in
                        VStack(spacing: 6) {
                            HZMomentMark(state: m.state)
                            Text(m.title).font(.caption2.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
                                .lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(m.title): \(m.state.hzSpoken)")
                    }
                }
                .padding(.vertical, 4)
                if isToday, let open {
                    HZPromptPill("Most: \(open.title.lowercased())") {
                        openPick(.cover(open.slot == "20:00" ? .este : .checkin))
                    }
                } else if isToday {
                    HZPromptPill("Új bejelentkezés") { openPick(.cover(.checkin)) }
                }
            }
        }
    }

    // MARK: - explore: the day's numbers on one instrument

    func hzNumbers(_ env: RitmusEnvironment, day d: String, brief: Brief?) -> some View {
        let n = numbers(env, day: d, brief: brief)
        let loading = brief == nil
        let stressWord: String? = n.stress.flatMap { s in
            switch s.tone {
            case .worse: "magasabb a szokottnál"
            case .better: "alacsonyabb a szokottnál"
            case .neutral: s.baseline == nil ? nil : "a szokott szinten"
            }
        }
        let kajaLine = n.kaja.map { "\($0) / 100" }
            ?? (kaja?.locked == true ? "még zárva" : (etel.day != nil || etel.dayProblem != nil ? "nincs pontszám" : "–"))
        return VStack(alignment: .leading, spacing: HZSpace.l) {
            HZSectionHead("A nap számai")
            HStack(alignment: .top, spacing: HZSpace.m) {
                hzGauge("Lépés", value: n.steps.map { Double($0) / Double(max(n.stepsGoal, 1)) },
                        center: n.steps.map(naploGrouped) ?? "–",
                        line: n.steps.map { _ in "cél \(naploGrouped(n.stepsGoal))" } ?? (loading ? " " : "nincs adat"),
                        colors: [Color(hex: 0xFFD08A), HZ.amber],
                        a11y: n.steps.map { "Lépés: \($0), a cél \(n.stepsGoal)" } ?? "Lépés: nincs adat")
                hzGauge("Kaja-pontszám", value: n.kaja.map { Double($0) / 100 }, center: n.kaja.map(String.init) ?? "–",
                        line: kajaLine, colors: [Color(hex: 0x9BE7C8), HZ.green],
                        a11y: n.kaja.map { "Kaja-pontszám: \($0) a százból" } ?? "Kaja-pontszám: nincs még")
            }
            Rectangle().fill(HZ.hairline).frame(height: 1)
            Button { onTab(.edzes) } label: {
                hzFact("Edzés", n.edzes.map { "\($0) perc" } ?? (brief?.day.session.map { _ in "tervezett" } ?? "0 perc"),
                       HZ.amberText, arrow: true)
            }
            .buttonStyle(HZPressStyle())
            .accessibilityLabel("Edzés: " + (n.edzes.map { "\($0) perc" } ?? "nincs kész edzés"))
            .accessibilityHint("Megnyitja az Edzés oldalt")
            hzFact("Kardió", n.kardio.map { "\($0) perc" } ?? "0 perc", HZ.greenText)
            hzFact("Stressz", n.stress.map { s in ["\(s.value) / 10", stressWord].compactMap { $0 }.joined(separator: " · ") }
                    ?? "nincs bejelentkezés",
                   n.stress?.tone == .worse ? HZ.coral : n.stress?.tone == .better ? HZ.greenText : HZ.ink2)
        }
        .hzPanel(.night)
    }

    private func hzGauge(_ title: String, value: Double?, center: String, line: String, colors: [Color], a11y: String) -> some View {
        VStack(spacing: 8) {
            HZRing(value: value, center: center, colors: colors, lineWidth: 8).frame(width: 96, height: 96)
            Text(title).font(HZFont.subhead.weight(.semibold)).foregroundStyle(HZ.ink)
            Text(line).font(.caption).foregroundStyle(HZ.ink2)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y)
    }

    private func hzFact(_ title: String, _ value: String, _ color: Color, arrow: Bool = false) -> some View {
        HStack {
            Text(title).font(HZFont.subhead).foregroundStyle(HZ.ink)
            Spacer()
            Text(value).font(HZFont.subhead.weight(.semibold)).foregroundStyle(color).monospacedDigit()
            if arrow { Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(HZ.ink3) }
        }
        .frame(minHeight: 32)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// One of the day's four moments as a small planet: lit when done, ringed when open now, faint when missed or later.
struct HZMomentMark: View {
    let state: DayFour.State
    var body: some View {
        ZStack {
            switch state {
            case .done:
                Circle().fill(HZ.arc).frame(width: 26, height: 26)
                HZCheckMark().stroke(.white, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                    .frame(width: 11, height: 9)
            case .now:
                Circle().strokeBorder(HZ.arc, lineWidth: 2.5).frame(width: 26, height: 26)
                Circle().fill(HZ.amber).frame(width: 8, height: 8)
            case .missed:
                Circle().strokeBorder(.white.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])).frame(width: 26, height: 26)
            default:
                Circle().strokeBorder(.white.opacity(0.3), lineWidth: 1.5).frame(width: 26, height: 26)
            }
        }
        .frame(width: 30, height: 30)
    }
}

struct HZCheckMark: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.midY))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.38, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        return p
    }
}

extension DayFour.State {
    var hzSpoken: String {
        switch self {
        case .done: "kész"
        case .now: "most esedékes"
        case .missed: "kimaradt"
        default: "később"
        }
    }
}
