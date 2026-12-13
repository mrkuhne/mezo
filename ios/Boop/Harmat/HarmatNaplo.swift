import SwiftUI
import BoopCore
import BoopDesign

// **Napló in the Harmat look** (`mezo-r36n9.433`). `NaploPage` keeps its state, reads, covers and sheets; this file is
// only its face. Role: „Hogy vagyok, és mi történt velem?" Glance = how many of the day's four check-ins are done and
// which one is open; explore = the day's averages, what was logged by hand, the journal; deep = the automatic numbers,
// A heted, Atlas's text on a past day.

extension NaploPage {
    private func hmDate(_ env: RitmusEnvironment?) -> Date {
        guard let env else { return Date() }
        return NaploCatchUpModel.noon(day(env), calendar: env.calendar) ?? Date()
    }

    /// The ground warms with the day's tension (the latest stress answer) — nothing new is measured.
    private func hmWarmth(_ env: RitmusEnvironment?) -> Double {
        guard let env, let s = NaploNumbers.latestStress(env.ledger.ledger(for: day(env)).checkIns) else { return 0.42 }
        return min(0.85, max(0.2, 0.2 + Double(s) / 10 * 0.6))
    }

    var harmatFace: some View {
        let shown = hmDate(env)
        let today = env?.today ?? HarmatDate.string(Date())
        let picked = env.map(day) ?? today
        return HMPage(page: "Napló", dateChip: HarmatDate.chip(shown), warmth: hmWarmth(env),
                      onCalendar: { if env != nil { calendarOpen = true } },
                      refresh: { await refresh() }) {
            HMHeader(page: "Napló", dateLine: HarmatDate.line(shown, today: picked == today),
                     days: env.map { e in
                         harmatWeek(selected: picked, today: today, mark: { d in
                             d <= today && NaploWeek.hasEntry(e.ledger.ledger(for: d)) ? .done : .none
                         })
                     } ?? [],
                     onPick: { d in if d <= today { pick(d) } },
                     onWeek: { weeks in pick(NaploWeek.shift(picked, weeks: weeks, today: today)) },
                     onCalendar: { if env != nil { calendarOpen = true } })
        } content: {
            VStack(spacing: 24) {
                if let env {
                    hmContent(env)
                } else {
                    HMSkeleton("Töltöm a naplódat", heights: [220, 140, 140]).padding(.top, 4)
                    hmHeted
                }
            }
            .padding(.top, 20)
        }
        .scrollDismissesKeyboard(.interactively)
        .onChange(of: harmatDay?.picked, initial: true) { _, d in
            guard let env else { return }
            let want = d ?? env.today
            if want != day(env), want <= env.today { pick(want) }
        }
        .onChange(of: selected) { _, d in harmatDay?.picked = d }
    }

    @ViewBuilder private var hmHeted: some View {
        if let aHeted { AHetedNaploRow(store: aHeted, onOpen: onHeted).padding(.horizontal, HM.margin) }
    }

    @ViewBuilder private func hmContent(_ env: RitmusEnvironment) -> some View {
        let d = day(env)
        let isToday = d == env.today
        let ledger = env.ledger.ledger(for: d)
        let brief = isToday ? morning?.brief : pastBrief
        let moments = DayFour.build(date: d, today: env.today, checkIns: ledger.checkIns, closed: ledger.close != nil,
                                    now: BoopClock.now(), calendar: env.calendar)
        HarmatFour(moments: moments, calendar: env.calendar, checkIns: ledger.checkIns,
                   detail: { c in
                       AnyView(VKCheckInDetail(heading: "\(CheckinDone.slotName(c.slot).uppercased()) · \(CheckinFlow.clock(c.capturedAt, env.calendar))",
                                               pending: env.showsPending(c, date: d), answers: CheckinDone.answers(c), note: c.note,
                                               snapshot: CheckinDone.figures(c)))
                   },
                   onNow: { slot in openPick(.cover(slot == "20:00" ? .este : .checkin)) },
                   onCatchUp: { slot in catchUpCover = NaploFourCover(date: d, slot: slot) },
                   onNew: isToday ? { openPick(.cover(.checkin)) } : nil)
            .hmAppear(0)
        if !isToday, let review = dayReviews?.review(for: d) { hmReview(review).hmAppear(1) }
        hmAverages(NaploDayAverages.build(day: ledger.checkIns,
                                          previous: NaploDayAverages.previousDays(d).map { env.ledger.ledger(for: $0).checkIns }))
            .hmAppear(1)
        hmManual(env, day: d, isToday: isToday).hmAppear(2)
        hmJournal(env, ledger: ledger, isToday: isToday).hmAppear(3)
        hmHeted.hmAppear(4)
        hmAuto(env, day: d, brief: brief?.date == d ? brief : nil).hmAppear(5)
    }

    // MARK: Atlas on a past day

    private func hmReview(_ review: DayReview) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                HMDew(size: 20)
                Text("Atlas a napról").font(.hmHeadline).foregroundStyle(HM.ink).accessibilityAddTraits(.isHeader)
            }
            if !review.chips.isEmpty {
                NapErtekelesFlow(spacing: 8) {
                    ForEach(review.chips, id: \.self) { chip in
                        HMChip(chip.label, tone: chip.tone == .good ? .good : (chip.tone == .watch ? .warm : .quiet))
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(review.chips.map(\.label).joined(separator: ", "))
            }
            Text(review.good).font(.body).lineSpacing(3).foregroundStyle(HM.ink).fixedSize(horizontal: false, vertical: true)
            if let next = review.next {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Másnapra").font(.hmCaption).foregroundStyle(HM.ink3)
                    Text(next).font(.body).lineSpacing(3).foregroundStyle(HM.ink).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hmPanel()
        .padding(.horizontal, HM.margin)
    }

    // MARK: The day's averages

    @ViewBuilder private func hmAverages(_ items: [NaploDayAverage]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HMSectionHead("A napod átlaga", note: "a négy bejelentkezésből").padding(.horizontal, HM.margin)
                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { i, a in
                        if i > 0 { HMDivider(inset: 0) }
                        hmAverage(a)
                    }
                }
                .hmPanel(padding: 16)
                .padding(.horizontal, HM.margin)
            }
        }
    }

    private func hmAverage(_ a: NaploDayAverage) -> some View {
        let tone: HMTone = a.higherIsWorse ? .warm : .good
        var spoken = "\(a.title): " + (a.day.map { naploOneDecimal($0) + " a tízből" } ?? "nincs adat")
        if let v = a.versusWeek { spoken += ", " + v.text }
        return HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(a.title).font(.subheadline.weight(.semibold)).foregroundStyle(HM.ink)
                if let v = a.versusWeek {
                    Text(v.text).font(.caption).foregroundStyle(v.good ? HM.emeraldText : HM.coralText)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("még nincs heti átlag").font(.caption).foregroundStyle(HM.ink3)
                }
            }
            Spacer(minLength: 6)
            // the four moments' own answers: one-highlight bars would lie here — every bar is the day
            HStack(alignment: .bottom, spacing: 5) {
                ForEach(Array(a.moments.enumerated()), id: \.offset) { _, v in
                    Capsule().fill(v == nil ? HM.track : tone.mark)
                        .frame(width: 7, height: v.map { 6 + CGFloat($0) * 2.6 } ?? 6)
                }
            }
            .frame(height: 34, alignment: .bottom)
            Text(a.day.map(naploOneDecimal) ?? "–").font(.hmNumberM).monospacedDigit().foregroundStyle(HM.ink)
                .frame(minWidth: 44, alignment: .trailing)
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    // MARK: Logged by hand

    @ViewBuilder private func hmManual(_ env: RitmusEnvironment, day d: String, isToday: Bool) -> some View {
        let _ = env.marksTick   // redraw on every tap and server read
        let counts = env.dayMarks.counts(day: d)
        let water = etel.day.map { (ml: Int($0.consumed.water.rounded()), target: Int($0.targets.water.rounded())) }
        let canWrite = Self.markWritable(d, today: env.today)
        VStack(alignment: .leading, spacing: 12) {
            HMSectionHead(isToday ? "Kézi rögzítés" : "Kézi rögzítés · ezen a napon").padding(.horizontal, HM.margin)
            VStack(spacing: 0) {
                HMRow("drop.fill", tone: .water, title: "Víz",
                      line: water.map { w in w.target > 0 ? "\(naploWater(w.ml)) / \(naploWater(w.target))" : naploWater(w.ml) }
                        ?? (etel.dayProblem != nil ? "most nem elérhető" : "–")) {
                    if water != nil {
                        Button { Task { markNote = await etel.addWater(200) } } label: {
                            Text("+2 dl").font(.hmLabel).foregroundStyle(HM.emeraldText)
                                .padding(.horizontal, 14).frame(minHeight: 44).background(Capsule().fill(HM.mintSoft))
                        }
                        .buttonStyle(HMPress())
                        .accessibilityLabel("Két deci víz hozzáadása")
                    }
                }
                .accessibilityElement(children: .contain)
                if let w = water, w.target > 0 {
                    HMMeter(Double(w.ml) / Double(w.target), tone: .water, height: 6).padding(.leading, 62).padding(.trailing, 10)
                        .padding(.bottom, 10).accessibilityHidden(true)
                }
                HMDivider(inset: 62)
                hmMark(env, .caffeine, day: d, count: counts[.caffeine], canWrite: canWrite)
                HMDivider(inset: 62)
                hmMark(env, .alcohol, day: d, count: counts[.alcohol], canWrite: canWrite)
                if isToday {
                    HMDivider(inset: 62)
                    Button { openPick(.quick(.supplements)) } label: {
                        HMRow("pills.fill", tone: .good, title: "Kiegészítők", line: "mai adagok") { hmArrow }
                    }
                    .buttonStyle(HMPress(tick: false))
                    .accessibilityHint("Megnyitja a mai adagokat")
                }
                HMDivider(inset: 62)
                Button { openPick(.quick(.sport)) } label: {
                    HMRow("figure.run", tone: .good, title: "Sport rögzítése") { hmArrow }
                }
                .buttonStyle(HMPress(tick: false))
            }
            .padding(.horizontal, 10)
            .hmPanel(padding: 6)
            .padding(.horizontal, HM.margin)
            if let markNote {
                Text(markNote).font(.footnote).foregroundStyle(HM.ink3)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, HM.margin + 4)
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
    }

    private var hmArrow: some View {
        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(HM.ink3).accessibilityHidden(true)
    }

    private func hmMark(_ env: RitmusEnvironment, _ kind: DayMarkKind, day d: String, count: Int?, canWrite: Bool) -> some View {
        let (icon, tone, title, unit, one): (String, HMTone, String, String, String) = switch kind {
        case .caffeine: ("cup.and.heat.waves.fill", .caution, "Koffein", "csésze", "Egy csésze")
        case .alcohol: ("wineglass.fill", .warm, "Alkohol", "ital", "Egy ital")
        }
        let c = count ?? 0
        return HMRow(icon, tone: tone, title: title, line: count.map { "\($0) \(unit)" } ?? "– \(unit)") {
            if canWrite {
                HStack(spacing: 8) {
                    hmStep("minus", "\(one) levonása", enabled: c > 0) { Task { await mark(env, kind, delta: -1, day: d) } }
                    Text("\(c)").font(.hmNumberS).monospacedDigit().foregroundStyle(count == nil ? HM.ink3 : HM.ink)
                        .frame(minWidth: 22).contentTransition(.numericText())
                        .animation(HMMotion.micro, value: c).accessibilityHidden(true)
                    hmStep("plus", "\(one) hozzáadása", enabled: true) { Task { await mark(env, kind, delta: 1, day: d) } }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(title): \(c) \(unit)")
    }

    private func hmStep(_ symbol: String, _ label: String, enabled: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.footnote.weight(.bold)).foregroundStyle(enabled ? HM.emeraldText : HM.ink3)
                .frame(width: 44, height: 44).background(Circle().fill(enabled ? HM.mintSoft : HM.tile))
        }
        .buttonStyle(HMPress())
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    // MARK: Journal

    @ViewBuilder private func hmJournal(_ env: RitmusEnvironment, ledger: DayLedger, isToday: Bool) -> some View {
        let lines = ledger.journal.filter { !($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .sorted { $0.capturedAt > $1.capturedAt }
        let words = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        VStack(alignment: .leading, spacing: 12) {
            HMSectionHead(isToday ? "Mai bejegyzések" : "Bejegyzések").padding(.horizontal, HM.margin)
            VStack(alignment: .leading, spacing: 14) {
                if isToday {
                    TextField("", text: $draft, prompt: Text("Mi történt ma?").foregroundStyle(HM.ink3), axis: .vertical)
                        .lineLimit(2...6).font(.body).foregroundStyle(HM.ink)
                        .focused($typing)
                        .padding(14)
                        .background(HM.tile, in: .rect(cornerRadius: HM.rTile, style: .continuous))
                        .accessibilityLabel("Napló sor")
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 10) { hmJournalActions(env, words: words) }
                        VStack(alignment: .leading, spacing: 10) { hmJournalActions(env, words: words) }
                    }
                } else {
                    HMPillButton("Hozzáírás", symbol: "square.and.pencil", kind: .quiet) { openPick(.quick(.journal)) }
                }
                if let journalProblem { Text(journalProblem).font(.footnote).foregroundStyle(HM.coralText) }
                if lines.isEmpty {
                    Text(isToday ? "Ma még nincs napló-sor." : "Erre a napra nincs napló-sor.").font(.footnote).foregroundStyle(HM.ink3)
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(lines) { line in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text(naploTime(line.capturedAt, calendar: env.calendar)).font(.footnote.weight(.semibold))
                                    .monospacedDigit().foregroundStyle(HM.ink3)
                                Text(line.text ?? "").font(.body).foregroundStyle(HM.ink).lineSpacing(3)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                                if line.pending {
                                    Image(systemName: "icloud.slash").font(.footnote).foregroundStyle(HM.ink3)
                                        .accessibilityLabel("Még nincs elküldve")
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .hmPanel()
            .padding(.horizontal, HM.margin)
        }
    }

    @ViewBuilder private func hmJournalActions(_ env: RitmusEnvironment, words: String) -> some View {
        HMPillButton(saving ? "Mentés…" : "Mentés", symbol: "checkmark", kind: words.isEmpty ? .quiet : .go) {
            Task { await saveJournal(env) }
        }
        .disabled(words.isEmpty || saving)
        HMPillButton("Másik napra", symbol: "calendar", kind: .quiet) { openPick(.quick(.journal)) }
    }

    // MARK: Automatic

    @ViewBuilder private func hmAuto(_ env: RitmusEnvironment, day d: String, brief: Brief?) -> some View {
        let n = numbers(env, day: d, brief: brief)
        let loading = brief == nil
        VStack(alignment: .leading, spacing: 12) {
            HMSectionHead("Automatikus", note: "óra, telefon, étkezések").padding(.horizontal, HM.margin)
            VStack(spacing: 0) {
                hmAutoRow("figure.walk", .warm, "Lépés",
                          n.steps.map { "\(naploGrouped($0)) / \(naploGrouped(n.stepsGoal))" } ?? (loading ? "–" : "nincs adat"),
                          ring: n.steps.map { Double($0) / Double(max(n.stepsGoal, 1)) },
                          a11y: n.steps.map { "Lépés: \($0), a cél \(n.stepsGoal)" } ?? "Lépés: nincs adat")
                HMDivider(inset: 62)
                Button { onTab(.edzes) } label: {
                    hmAutoRow("dumbbell.fill", .good, "Edzés",
                              n.edzes.map { "\($0) perc" } ?? (brief?.day.session.map { _ in "tervezett" } ?? "0 perc"),
                              arrow: true, a11y: "Edzés: " + (n.edzes.map { "\($0) perc" } ?? "nincs kész edzés"))
                }
                .buttonStyle(HMPress(tick: false))
                .accessibilityHint("Megnyitja az Edzés oldalt")
                HMDivider(inset: 62)
                hmAutoRow("heart.fill", .good, "Kardió", n.kardio.map { "\($0) perc" } ?? "0 perc",
                          a11y: "Kardió: \(n.kardio ?? 0) perc")
                HMDivider(inset: 62)
                hmStress(n.stress)
                HMDivider(inset: 62)
                hmAutoRow("fork.knife", .warm, "Étel-pontszám",
                          n.kaja.map { "\($0) / 100" } ?? (kaja?.locked == true ? "még zárva"
                              : (etel.day != nil || etel.dayProblem != nil ? "nincs pontszám" : "–")),
                          ring: n.kaja.map { Double($0) / 100 },
                          a11y: n.kaja.map { "Étel-pontszám: \($0) a százból" } ?? "Étel-pontszám: nincs még")
            }
            .padding(.horizontal, 10)
            .hmPanel(padding: 6)
            .padding(.horizontal, HM.margin)
        }
    }

    private func hmAutoRow(_ symbol: String, _ tone: HMTone, _ title: String, _ value: String, ring: Double? = nil,
                           arrow: Bool = false, valueTone: HMTone = .plain, a11y: String) -> some View {
        HMRow(symbol, tone: tone, title: title, line: nil) {
            Text(value).font(.subheadline.weight(.medium)).monospacedDigit().foregroundStyle(valueTone == .plain ? HM.ink2 : valueTone.text)
                .multilineTextAlignment(.trailing).lineLimit(2).minimumScaleFactor(0.8)
            if let ring { HMRing(min(1, ring), tone: tone, width: 4).frame(width: 26, height: 26) }
            if arrow { hmArrow }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y)
    }

    private func hmStress(_ s: NaploNumbers.Stress?) -> some View {
        let word: String? = s.flatMap { s in
            switch s.tone {
            case .worse: "magasabb a szokottnál"
            case .better: "alacsonyabb a szokottnál"
            case .neutral: s.baseline == nil ? nil : "a szokott szinten"
            }
        }
        let tone: HMTone = switch s?.tone { case .worse: .warm; case .better: .good; default: .plain }
        let value = s.map { s in ["\(s.value) / 10", word].compactMap { $0 }.joined(separator: " · ") } ?? "nincs bejelentkezés"
        return hmAutoRow("waveform.path.ecg", .warm, "Stressz", value, valueTone: s == nil ? .quiet : tone,
                         a11y: "Stressz: " + (s.map { "\($0.value) a tízből" + (word.map { ", \($0)" } ?? "") } ?? "nincs bejelentkezés"))
    }
}

/// **The day's four check-ins on the day's arc** — the look's arch carries the four moments from morning to night:
/// done ones are filled, the open one breathes, a missed one is a dashed ring with *Pótlom* inside the 7-day window.
/// A done moment opens its answers in place.
struct HarmatFour: View {
    let moments: [DayFour.Moment]
    let calendar: Calendar
    let checkIns: [LedgerCheckIn]
    let detail: (LedgerCheckIn) -> AnyView
    let onNow: (String) -> Void
    let onCatchUp: (String) -> Void
    var onNew: (() -> Void)? = nil
    @State private var selected: String?
    @State private var breathe = false
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.dynamicTypeSize) private var typeSize

    private static let symbols: [String: String] = [
        "06:30": "sunrise.fill", "10:00": "sun.max.fill", "14:00": "sun.haze.fill", "20:00": "moon.stars.fill",
    ]
    private var done: Int { moments.filter { if case .done = $0.state { true } else { false } }.count }
    private var open: DayFour.Moment? { moments.first { $0.state == .now } }

    private var verdict: [HMWord] {
        if let open { return [HMWord("A "), HMWord("\(open.title.lowercased())i", .warm), HMWord(" bejelentkezés most nyitva.")] }
        switch done {
        case 4: return [HMWord("Mind a "), HMWord("négy", .good), HMWord(" bejelentkezés megvan.")]
        case 0: return [HMWord("Ezen a napon még nincs bejelentkezés.")]
        default: return [HMWord("\(done)", .good), HMWord(" a négy bejelentkezésből kész.")]
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HMVerdict(verdict).padding(.horizontal, HM.margin)
            VStack(alignment: .leading, spacing: 16) {
                arc
                if let slot = selected, let c = checkIns.filter({ $0.slot == slot }).max(by: { $0.capturedAt < $1.capturedAt }) {
                    detail(c).padding(14)
                        .background(HM.tile, in: .rect(cornerRadius: HM.rTile, style: .continuous))
                        .transition(.opacity.combined(with: .move(edge: .top)))
                } else if done > 0 {
                    Text("Koppints egy kész bejelentkezésre a válaszaidért.").font(.footnote).foregroundStyle(HM.ink3)
                }
                if let open {
                    HMPillButton("Most kitöltöm · \(open.title)", symbol: "arrow.right", kind: .warm, wide: true) { onNow(open.slot) }
                        .accessibilityHint("Elindítja a \(open.title.lowercased())i bejelentkezést")
                } else if let onNew {
                    HMPillButton("Új bejelentkezés", symbol: "plus", kind: .quiet, action: onNew)
                }
            }
            .hmPanel()
            .padding(.horizontal, HM.margin)
        }
        .onAppear {
            guard !still, open != nil else { return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { breathe = true }
        }
    }

    private var arc: some View {
        let stacked = typeSize.isAccessibilitySize
        let columns = stacked ? [GridItem(.flexible(), alignment: .top), GridItem(.flexible(), alignment: .top)]
                              : Array(repeating: GridItem(.flexible(), spacing: 4, alignment: .top), count: 4)
        return ZStack(alignment: .top) {
            if !stacked {
                // the day's arc behind the four moments
                HarmatDayArc().stroke(HM.track, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [2, 6]))
                    .frame(height: 44).padding(.horizontal, 34).padding(.top, 4)
                    .accessibilityHidden(true)
            }
            LazyVGrid(columns: columns, alignment: .center, spacing: 14) {
                ForEach(Array(moments.enumerated()), id: \.element.id) { i, m in
                    node(m).padding(.top, stacked ? 0 : (i == 0 || i == 3 ? 22 : 0))
                }
            }
        }
    }

    @ViewBuilder private func node(_ m: DayFour.Moment) -> some View {
        let symbol = Self.symbols[m.slot] ?? "circle"
        VStack(spacing: 6) {
            ZStack {
                switch m.state {
                case .done:
                    Circle().fill(HM.emeraldFill)
                    Image(systemName: symbol).font(.title3).foregroundStyle(HM.onFill)
                    Image(systemName: "checkmark").font(.system(size: 9, weight: .black)).foregroundStyle(HM.emeraldFill)
                        .frame(width: 18, height: 18).background(Circle().fill(HM.onFill))
                        .overlay(Circle().strokeBorder(HM.emeraldFill, lineWidth: 1.5)).offset(x: 20, y: 20)
                case .now:
                    Circle().fill(HM.peachSoft)
                    Circle().strokeBorder(HM.coral, lineWidth: 2.5).scaleEffect(breathe ? 1.12 : 1).opacity(breathe ? 0.35 : 1)
                    Image(systemName: symbol).font(.title3).foregroundStyle(HM.coralText)
                case .missed:
                    Circle().strokeBorder(HM.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                    Image(systemName: symbol).font(.title3).foregroundStyle(HM.ink3)
                case .upcoming:
                    Circle().fill(HM.tile)
                    Image(systemName: symbol).font(.title3).foregroundStyle(HM.ink3)
                }
            }
            .frame(width: 58, height: 58)
            .overlay { if selected == m.slot { Circle().strokeBorder(HM.ink, lineWidth: 2).padding(-4) } }
            Text(m.title).font(.subheadline.weight(.semibold)).foregroundStyle(HM.ink).lineLimit(1).minimumScaleFactor(0.75)
            Group {
                switch m.state {
                case .done(let time, let energy):
                    Text(naploTime(time, calendar: calendar) + (energy.map { "\nenergia \($0)" } ?? ""))
                        .font(.caption).foregroundStyle(HM.ink2).multilineTextAlignment(.center)
                case .missed(let catchUp):
                    Text("kimaradt").font(.caption).foregroundStyle(HM.ink3)
                    if catchUp {
                        Button { onCatchUp(m.slot) } label: {
                            Text("Pótlom").font(.caption.weight(.semibold)).foregroundStyle(HM.emeraldText)
                                .padding(.horizontal, 12).frame(minHeight: 32).background(Capsule().fill(HM.mintSoft))
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        .buttonStyle(HMPress())
                    }
                case .now:
                    Text("most").font(.caption.weight(.semibold)).foregroundStyle(HM.coralText)
                case .upcoming(let when):
                    Text(when).font(.caption).foregroundStyle(HM.ink3).multilineTextAlignment(.center)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
        .onTapGesture {
            guard case .done = m.state else { return }
            withAnimation(still ? .easeInOut(duration: 0.2) : HMMotion.component) { selected = selected == m.slot ? nil : m.slot }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(spoken(m))
        .accessibilityAddTraits({ if case .done = m.state { return .isButton } else { return [] } }())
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

/// The day's arc: a low arch from the morning's node to the night's.
struct HarmatDayArc: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY), control: CGPoint(x: r.midX, y: r.minY - r.height))
        return p
    }
}
