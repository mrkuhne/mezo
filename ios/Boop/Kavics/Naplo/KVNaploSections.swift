import SwiftUI
import BoopCore
import BoopDesign

// MARK: - The blocks of the Kavics Napló page

extension KVNaploPage {
    // MARK: Atlas a napról (past day)

    func atlasReview(_ review: DayReview) -> some View {
        VStack(alignment: .leading, spacing: KV.s12) {
            HStack(spacing: 8) {
                KVAtlasMark(size: 22)
                Text("Atlas a napról").kvLabel(KV.ink2).accessibilityAddTraits(.isHeader)
            }
            if !review.chips.isEmpty {
                NapErtekelesFlow(spacing: 8) {
                    ForEach(review.chips, id: \.self) { chip in
                        KVChip(text: chip.label, hue: chip.tone == .good ? .sage : (chip.tone == .watch ? .honey : nil))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(review.chips.map(\.label).joined(separator: ", "))
            }
            Text(review.good).font(KVType.body).lineSpacing(3).foregroundStyle(KV.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let next = review.next {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Másnapra").kvLabel(KVHue.mist.ink)
                    Text(next).font(KVType.body).lineSpacing(3).foregroundStyle(KV.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(KV.s20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kvFlat(radius: KV.rCard, tint: KVHue.mist.tint)
    }

    // MARK: Hero — a nap négy bejelentkezése

    func fourCard(_ env: RitmusEnvironment, day d: String, isToday: Bool, ledger: DayLedger) -> some View {
        KVNaploFour(
            moments: DayFour.build(date: d, today: env.today, checkIns: ledger.checkIns, closed: ledger.close != nil,
                                   now: BoopClock.now(), calendar: env.calendar),
            calendar: env.calendar, checkIns: ledger.checkIns, openSlot: $openSlot,
            detail: { c in
                KVNaploDetail(heading: "\(CheckinDone.slotName(c.slot).uppercased()) · \(CheckinFlow.clock(c.capturedAt, env.calendar))",
                              pending: env.showsPending(c, date: d), answers: CheckinDone.answers(c), note: c.note,
                              snapshot: CheckinDone.figures(c))
            },
            onNow: { slot in openPick(.cover(slot == "20:00" ? .este : .checkin)) },
            onCatchUp: { slot in catchUpCover = NaploFourCover(date: d, slot: slot) },
            onNew: isToday ? { openPick(.cover(.checkin)) } : nil)
    }

    // MARK: 01 · Napló

    func journalSection(_ env: RitmusEnvironment, ledger: DayLedger, isToday: Bool) -> some View {
        let shown = ledger.journal
            .filter { !($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .sorted { $0.capturedAt > $1.capturedAt }
        let words = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        return VStack(alignment: .leading, spacing: 0) {
            KVSectionLabel(index: 1, title: "Napló", hue: .mist)
            VStack(alignment: .leading, spacing: KV.s12) {
                if isToday {
                    TextField("", text: $draft, prompt: Text("Mi történt ma?").foregroundStyle(KV.ink3), axis: .vertical)
                        .lineLimit(2...6)
                        .font(KVType.body).foregroundStyle(KV.ink)
                        .tint(KVHue.sage.strong)
                        .focused($typing)
                        .padding(KV.s16)
                        .frame(maxWidth: .infinity, minHeight: 72, alignment: .topLeading)
                        .kvWell(radius: KV.rTile)
                        .accessibilityLabel("Napló sor")
                    HStack(spacing: KV.s8) {
                        KVRoundButton(symbol: "calendar", label: "Másik napra", hint: "Napló-sor egy másik napra") {
                            openPick(.quick(.journal))
                        }
                        Spacer(minLength: 0)
                        if !words.isEmpty {
                            KVRoundButton(symbol: "checkmark", label: saving ? "Mentés folyamatban" : "Mentés",
                                          hint: "Elmenti a napló-sort", primary: true) {
                                Task { await saveJournal(env) }
                            }
                            .disabled(saving).opacity(saving ? 0.6 : 1)
                            .transition(.scale(scale: 0.9).combined(with: .opacity))
                        }
                    }
                    .animation(KVMotion.pick(KVMotion.component, reduce: reduceMotion), value: words.isEmpty)
                } else {
                    KVRoundButton(symbol: "plus", label: "Hozzáírás", hint: "Napló-sor ehhez a naphoz") { openPick(.quick(.journal)) }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                if let journalProblem {
                    KVNotice(text: journalProblem, symbol: "exclamationmark.circle")
                }
                if !shown.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(shown.enumerated()), id: \.element.id) { i, line in
                            if i > 0 { KVHair() }
                            journalLine(line, calendar: env.calendar)
                                .transition(.move(edge: .top).combined(with: .opacity))
                        }
                    }
                    .padding(.top, KV.s4)
                    .animation(KVMotion.pick(KVMotion.nav, reduce: reduceMotion), value: shown.map(\.id))
                }
            }
            .padding(.horizontal, KV.margin)
        }
        .sensoryFeedback(.success, trigger: savedTick)
    }

    private func journalLine(_ line: LedgerJournal, calendar: Calendar) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: KV.s12) {
            Text(naploTime(line.capturedAt, calendar: calendar)).font(KVType.numS).foregroundStyle(KV.ink3)
                .frame(minWidth: 46, alignment: .leading)
            Text(line.text ?? "").font(KVType.body).foregroundStyle(KV.ink).lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if line.pending {
                Image(systemName: "icloud.slash").font(.system(size: 13, weight: .regular)).foregroundStyle(KV.ink3)
                    .accessibilityLabel("Még nincs elküldve")
            }
        }
        .padding(.vertical, KV.s12)
        .accessibilityElement(children: .combine)
    }

    // MARK: 02 · A napod átlaga

    func averageSection(_ items: [NaploDayAverage], index: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            KVSectionLabel(index: index, title: "Napi átlag", hue: .mist)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: KV.s12), GridItem(.flexible())], spacing: KV.s12) {
                ForEach(items) { KVNaploAverageTile(item: $0) }
            }
            .padding(.horizontal, KV.margin)
        }
    }

    // MARK: 03 · Kézi rögzítés

    func manualSection(_ env: RitmusEnvironment, day d: String, isToday: Bool, index: Int) -> some View {
        let _ = env.marksTick   // redraw on every tap and server read
        let counts = env.dayMarks.counts(day: d)
        let water = etel.day.map { (ml: Int($0.consumed.water.rounded()), target: Int($0.targets.water.rounded())) }
        let canWrite = NaploPage.markWritable(d, today: env.today)
        return VStack(alignment: .leading, spacing: 0) {
            KVSectionLabel(index: index, title: isToday ? "Kézi rögzítés" : "Kézi rögzítés", hue: .mist)
            VStack(alignment: .leading, spacing: KV.s12) {
                waterTile(water)
                HStack(alignment: .top, spacing: KV.s12) {
                    countTile(env, .caffeine, day: d, count: counts[.caffeine], canWrite: canWrite)
                    countTile(env, .alcohol, day: d, count: counts[.alcohol], canWrite: canWrite)
                }
                HStack(alignment: .top, spacing: KV.s12) {
                    if isToday {
                        KVNaploActionTile(symbol: "pills", title: "Kiegészítők", sub: nil, hue: .sage,
                                          a11y: "Kiegészítők. Megnyitja a mai adagokat.") { openPick(.quick(.supplements)) }
                    }
                    KVNaploActionTile(symbol: "figure.run", title: "Sport", sub: nil, hue: .clay,
                                      a11y: "Sport rögzítése") { openPick(.quick(.sport)) }
                }
                if let markNote {
                    Text(markNote).font(KVType.callout).foregroundStyle(KV.ink2)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, KV.s4)
                        .accessibilityAddTraits(.updatesFrequently)
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, KV.margin)
            .animation(KVMotion.pick(KVMotion.component, reduce: reduceMotion), value: markNote)
        }
    }

    private func waterTile(_ water: (ml: Int, target: Int)?) -> some View {
        // the goal is a notch at 80 % of the groove, so an overshoot still shows past it
        let ratio: Double? = water.flatMap { $0.target > 0 ? Double($0.ml) / (Double($0.target) * 1.25) : nil }
        return VStack(alignment: .leading, spacing: KV.s12) {
            HStack(spacing: KV.s8) {
                KVIcon(glyph: .drop, size: 22).foregroundStyle(KVHue.mist.ink)
                Spacer(minLength: 0)
                if water != nil {
                    KVRoundButton(symbol: "plus", label: "Két deci víz hozzáadása", hint: "Hozzáad 2 decit a mai vízhez",
                                  primary: true) {
                        Task { markNote = await etel.addWater(200) }
                    }
                }
            }
            Group {
                if let water {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        KVNumber(text: naploWater(water.ml), font: KVType.numM)
                    }
                } else {
                    Text(etel.dayProblem != nil ? "most nem elérhető" : "–").font(KVType.callout).foregroundStyle(KV.ink3)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(water.map { "Víz: \(naploWater($0.ml))" + ($0.target > 0 ? ", a cél \(naploWater($0.target))" : "") }
                                ?? "Víz: nincs adat")
            KVTrack(value: ratio, hue: .mist, target: water.flatMap { $0.target > 0 ? 0.8 : nil })
        }
        .padding(KV.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kvRaised(radius: KV.rTile, lift: 0.8)
    }

    private func countTile(_ env: RitmusEnvironment, _ kind: DayMarkKind, day d: String, count: Int?, canWrite: Bool) -> some View {
        let (symbol, hue, title, unit, one): (String, KVHue, String, String, String) = switch kind {
        case .caffeine: ("cup.and.saucer", .honey, "Koffein", "csésze", "Egy csésze")
        case .alcohol: ("wineglass", .clay, "Alkohol", "ital", "Egy ital")
        }
        let c = count ?? 0
        let tile = VStack(alignment: .leading, spacing: KV.s12) {
            HStack(spacing: KV.s8) {
                Image(systemName: symbol).font(.system(size: 17, weight: .regular)).foregroundStyle(hue.ink)
                    .accessibilityHidden(true)
            }
            if canWrite {
                HStack(spacing: KV.s8) {
                    KVRoundButton(symbol: "minus", label: "\(one) levonása") { Task { await mark(env, kind, delta: -1, day: d) } }
                        .disabled(c == 0).opacity(c == 0 ? 0.4 : 1)
                    // writable day: nothing logged reads as 0 (as VoiceOver always said), not a dash
                    KVNumber(text: String(c), font: KVType.numM, color: c == 0 ? KV.ink2 : KV.ink)
                        .contentTransition(.numericText())
                        .animation(KVMotion.micro, value: c)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .kvWell()
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(title): \(c) \(unit)")
                        .accessibilityAddTraits(.updatesFrequently)
                    KVRoundButton(symbol: "plus", label: "\(one) hozzáadása") { Task { await mark(env, kind, delta: 1, day: d) } }
                }
            } else {
                KVNumber(text: count.map(String.init) ?? "–", font: KVType.numL, color: count == nil ? KV.ink3 : KV.ink)
                    .frame(minHeight: 44, alignment: .leading)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(title): \(c) \(unit)")
            }
        }
        .padding(14)
        .accessibilityElement(children: .contain)
        .frame(maxWidth: .infinity, alignment: .leading)
        return Group {
            if canWrite { tile.kvRaised(radius: KV.rTile, lift: 0.8) } else { tile.kvFlat(radius: KV.rTile, tint: KVHue.mist.tint) }
        }
    }

    // MARK: 04 · A heted

    @ViewBuilder var hetedRow: some View {
        if let aHeted { KVNaploHeted(store: aHeted, onOpen: onHeted).id("heted") }
    }

    // MARK: 05 · Automatikus

    func autoSection(_ env: RitmusEnvironment, day d: String, brief: Brief?, index: Int) -> some View {
        let n = numbers(env, day: d, brief: brief)
        let loading = brief == nil
        let stress = n.stress
        let stressWord: String? = stress.flatMap { s in
            switch s.tone {
            case .worse: "magasabb a szokottnál"
            case .better: "alacsonyabb a szokottnál"
            case .neutral: s.baseline == nil ? nil : "a szokott szinten"
            }
        }
        let stressHue: KVHue = switch stress?.tone { case .worse: .brick; case .better: .sage; default: .clay }
        let stressWay: KVTrend.Way = switch stress?.tone { case .worse: .up; case .better: .down; default: .flat }
        let stressGood: Bool? = switch stress?.tone { case .worse: false; case .better: true; default: nil }
        let edzesValue = n.edzes.map { "\($0) p" } ?? (brief?.day.session.map { _ in "tervezett" } ?? "0 p")
        let kajaValue = n.kaja.map(String.init) ?? "–"
        return VStack(alignment: .leading, spacing: 0) {
            KVSectionLabel(index: index, title: "Automatikus", hue: .mist)
            VStack(alignment: .leading, spacing: 0) {
                // the ring is the goal: the steps are a bare number, filled towards the day's step goal
                KVNaploAutoRow(symbol: "figure.walk", title: "Lépés",
                               value: n.steps.map { naploGrouped($0) } ?? "–",
                               valueColor: n.steps == nil ? KV.ink3 : KV.ink,
                               ring: n.steps.map { Double($0) / Double(max(n.stepsGoal, 1)) }, ringHue: .mist,
                               a11y: n.steps.map { "Lépés: \($0), a cél \(n.stepsGoal)" } ?? (loading ? "Lépés: töltöm" : "Lépés: nincs adat"))
                KVHair().padding(.horizontal, KV.s12)
                // the one row that opens something: the Edzés tab — raised, with a chevron
                Button { onTab(.edzes) } label: {
                    KVNaploAutoRow(symbol: "dumbbell", title: "Edzés", value: edzesValue,
                                   valueColor: n.edzes == nil ? KV.ink3 : KV.ink, ring: nil, ringHue: .clay, chevron: true,
                                   a11y: "Edzés: " + (n.edzes.map { "\($0) perc" } ?? "nincs kész edzés"))
                        .kvRaised(radius: KV.rTile, lift: 0.7)
                        .contentShape(RoundedRectangle(cornerRadius: KV.rTile, style: .continuous))
                }
                .buttonStyle(.kvPress)
                .accessibilityHint("Megnyitja az Edzés oldalt")
                .padding(.vertical, KV.s8)
                KVNaploAutoRow(symbol: "heart", title: "Kardió", value: n.kardio.map { "\($0) p" } ?? "0 p",
                               valueColor: n.kardio == nil ? KV.ink3 : KV.ink, ring: nil, ringHue: .clay,
                               a11y: "Kardió: \(n.kardio ?? 0) perc")
                KVHair().padding(.horizontal, KV.s12)
                // the ring is the 0–10 answer, coloured by the usual level (brick above it, sage below), with the arrow
                KVNaploAutoRow(symbol: "waveform.path.ecg", title: "Stressz",
                               value: stress.map { String($0.value) } ?? "–",
                               valueColor: stress == nil ? KV.ink3 : KV.ink,
                               ring: stress.map { Double($0.value) / 10 }, ringHue: stressHue,
                               trend: stress.flatMap { $0.baseline == nil ? nil : (stressWay, stressGood) },
                               a11y: "Stressz: " + (stress.map { "\($0.value) a tízből" + (stressWord.map { ", \($0)" } ?? "") } ?? "nincs bejelentkezés"))
                KVHair().padding(.horizontal, KV.s12)
                KVNaploAutoRow(symbol: "fork.knife", title: "Kaja-pontszám", value: kajaValue,
                               valueColor: n.kaja == nil ? KV.ink3 : KV.ink,
                               ring: n.kaja.map { Double($0) / 100 }, ringHue: .honey,
                               a11y: n.kaja.map { "Kaja-pontszám: \($0) a százból" }
                                   ?? (kaja?.locked == true ? "Kaja-pontszám: még zárva" : "Kaja-pontszám: nincs még"))
            }
            .padding(.horizontal, KV.s8)
        }
    }
}

// MARK: - Hero: the four pebbles

/// „A nap négy bejelentkezése”: the counter, the open-slot line and the four moments as pebbles on a shallow arc. A done
/// pebble opens its answers in place under the arc (the embedded flow of this page); the open moment is the one call
/// to action. Past days read only.
struct KVNaploFour: View {
    let moments: [DayFour.Moment]
    let calendar: Calendar
    let checkIns: [LedgerCheckIn]
    @Binding var openSlot: String?
    let detail: (LedgerCheckIn) -> KVNaploDetail
    let onNow: (String) -> Void
    let onCatchUp: (String) -> Void
    /// Today with the open moment already done: a fresh check-in overwrites it (nil on other days).
    var onNew: (() -> Void)? = nil
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let pebble: CGFloat = 58
    /// The arc: the outer pebbles sit a little lower than the inner two.
    private static let drop: [CGFloat] = [16, 3, 3, 16]

    private var done: Int { moments.filter { if case .done = $0.state { true } else { false } }.count }
    private var open: DayFour.Moment? { moments.first { $0.state == .now } }
    private var chosen: LedgerCheckIn? {
        guard let slot = openSlot else { return nil }
        return checkIns.filter { $0.slot == slot }.max(by: { $0.capturedAt < $1.capturedAt })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: KV.s20) {
            head
            arc
            if let c = chosen {
                detail(c)
                    .transition(.opacity.combined(with: .scale(scale: 0.94, anchor: .top)).combined(with: .offset(y: -8)))
            }
            actions
        }
        .padding(KV.s20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kvRaised(tint: KVHue.mist.tint)
        .animation(KVMotion.pick(KVMotion.component, reduce: reduceMotion), value: openSlot)
        .sensoryFeedback(.selection, trigger: openSlot)
    }

    private var head: some View {
        HStack(alignment: .top, spacing: KV.s12) {
            VStack(alignment: .leading, spacing: KV.s8) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    KVNumber(text: "\(done)", font: KVType.numXL)
                    Text("/ 4").font(KVType.numM).foregroundStyle(KV.ink3)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("A nap négy bejelentkezése: \(done) a négyből kész"
                                    + (open.map { ". A \($0.title.lowercased())i bejelentkezés most nyitva" } ?? ""))
                .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 0)
            KVHeroArt(name: "kv-hero-naplo", hue: .mist, height: 64)
        }
    }

    // MARK: the arc

    @ViewBuilder private var arc: some View {
        if typeSize.isAccessibilitySize {
            LazyVGrid(columns: [GridItem(.flexible(), alignment: .top), GridItem(.flexible(), alignment: .top)], spacing: KV.s16) {
                ForEach(moments) { moment($0) }
            }
        } else {
            HStack(alignment: .top, spacing: 0) {
                ForEach(Array(moments.enumerated()), id: \.element.id) { i, m in
                    moment(m).padding(.top, Self.drop[min(i, 3)])
                }
            }
            .background { arcLine }
        }
    }

    /// The hairline that joins the four pebbles (behind them).
    private var arcLine: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let r = Self.pebble / 2
            let ends = Self.drop[0] + r, mid = Self.drop[1] + r
            let x0 = w / 8, x3 = w * 7 / 8
            Path { p in
                p.move(to: CGPoint(x: x0, y: ends))
                p.addQuadCurve(to: CGPoint(x: x3, y: ends), control: CGPoint(x: w / 2, y: 2 * mid - ends))
            }
            .stroke(KV.sand, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1, 5]))
        }
        .accessibilityHidden(true)
    }

    // MARK: one pebble

    @ViewBuilder private func moment(_ m: DayFour.Moment) -> some View {
        let isDone: Bool = { if case .done = m.state { true } else { false } }()
        let isNow = m.state == .now
        let lit = openSlot == m.slot
        let column = VStack(spacing: KV.s8) {
            disc(m, lit: lit)
            Text(m.title).font(KVType.callout).foregroundStyle(KV.ink)
            caption(m)
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
        let isCatchUp: Bool = { if case .missed(true) = m.state { true } else { false } }()
        if isDone || isNow || isCatchUp {
            Button {
                if isDone { openSlot = lit ? nil : m.slot } else if isNow { onNow(m.slot) } else { onCatchUp(m.slot) }
            } label: { column }
            .buttonStyle(.kvPress)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(isNow ? "Most kitöltöm: \(m.title)" : (isCatchUp ? "Pótlom: \(m.title)" : a11y(m)))
            .accessibilityValue(isNow || isCatchUp ? a11y(m) : "")
            .accessibilityHint(isDone ? (lit ? "Elrejti a válaszaidat." : "Megmutatja a válaszaidat.")
                                      : (isNow ? "Elindítja a \(m.title.lowercased())i bejelentkezést" : "Pótolja a kimaradt bejelentkezést"))
            .accessibilityAddTraits(lit ? [.isButton, .isSelected] : .isButton)
        } else {
            column
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(a11y(m))
        }
    }

    @ViewBuilder private func disc(_ m: DayFour.Moment, lit: Bool) -> some View {
        let size = Self.pebble
        ZStack {
            switch m.state {
            case .done:
                Circle().fill(KVHue.mist.strong)
                    .shadow(color: KV.liftShade, radius: lit ? 9 : 5, x: 2, y: lit ? 7 : 4)
                Image(systemName: "checkmark").font(.system(size: 20, weight: .semibold)).foregroundStyle(KVHue.mist.onStrong)
                if lit {
                    Circle().strokeBorder(KVHue.mist.ink.opacity(0.55), lineWidth: 1.5).padding(-5)
                }
            case .now:
                // the open moment is the page's one call to action: a filled sage pebble with the arrow
                Circle().fill(KVHue.sage.strong)
                    .shadow(color: KV.liftShade, radius: 8, x: 3, y: 5)
                Image(systemName: "arrow.right").font(.system(size: 20, weight: .semibold)).foregroundStyle(KV.onSage)
            case .missed(let catchUp):
                Circle().fill(KVHue.mist.tint)
                Circle().strokeBorder(KVHue.brick.strong, style: StrokeStyle(lineWidth: 1.6, dash: [4, 4]))
                if catchUp {
                    Image(systemName: "arrow.uturn.backward").font(.system(size: 16, weight: .medium)).foregroundStyle(KVHue.brick.ink)
                }
            case .upcoming:
                // a shallow mist-tinted cup, not a black hole in the dark look
                KVWellShape(radius: size / 2, tint: KVHue.mist.tint)
                Circle().strokeBorder(KVHue.mist.ink.opacity(0.18), lineWidth: 1)
            }
        }
        .frame(width: size, height: size)
        .scaleEffect(lit ? 1.08 : 1)
        .offset(y: lit ? -4 : 0)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func caption(_ m: DayFour.Moment) -> some View {
        switch m.state {
        case .done(let time, let energy):
            VStack(spacing: 1) {
                Text(naploTime(time, calendar: calendar)).font(KVType.numS).foregroundStyle(KV.ink)
                if let energy {
                    HStack(spacing: 2) {
                        Image(systemName: "bolt.fill").font(.system(size: 9, weight: .regular))
                        Text("\(energy)").font(KVType.caption)
                    }
                    .foregroundStyle(KV.ink2)
                }
            }
        case .missed, .now:
            EmptyView()   // the dashed brick ring / the filled sage pebble say it
        case .upcoming(let when):
            Text(when).font(KVType.caption).foregroundStyle(KV.ink3)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: actions

    @ViewBuilder private var actions: some View {
        // the open moment's pebble is the button; once all are filled, a fresh check-in is the plus
        if open == nil, let onNew {
            HStack {
                Spacer(minLength: 0)
                KVRoundButton(symbol: "plus", label: "Új bejelentkezés", hint: "Új bejelentkezést ír a mai napra", action: onNew)
            }
        }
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

/// The answers of one check-in, in a well that grows out of the arc: its answers in three columns, the optional
/// sentence, then „Az órád ekkor” (pulzus · HRV · lépés · alvás).
struct KVNaploDetail: View {
    let heading: String
    let pending: Bool
    let answers: [CheckInDetailAnswer]
    let note: String?
    let snapshot: CheckInSnapshotFigures

    var body: some View {
        VStack(alignment: .leading, spacing: KV.s16) {
            HStack(spacing: 6) {
                Text(vkSentence(heading)).font(KVType.bodyStrong).foregroundStyle(KVHue.mist.ink)
                Spacer(minLength: 0)
                if pending {
                    Image(systemName: "icloud.slash").font(.system(size: 12, weight: .regular)).foregroundStyle(KV.ink2)
                    Text("még a telefonon").font(KVType.caption).foregroundStyle(KV.ink2)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .topLeading), count: 3),
                      alignment: .leading, spacing: KV.s12) {
                ForEach(answers.indices, id: \.self) { i in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(answers[i].value ?? "—").font(KVType.numM).foregroundStyle(KV.ink)
                        Text(answers[i].label).font(KVType.caption).foregroundStyle(KV.ink2)
                            .lineLimit(2).minimumScaleFactor(0.8)
                        if let detail = answers[i].detail {
                            Text(detail).font(KVType.caption).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            if let note, !note.isEmpty {
                Text("„\(note)”").font(KVType.body).foregroundStyle(KV.ink).lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            KVHair()
            // „Az órád ekkor”: the watch's four readings as icon + value
            HStack(alignment: .top, spacing: KV.s8) {
                fact("heart", "pulzus", snapshot.hr.map(String.init) ?? "—")
                fact("waveform.path.ecg", hrvLabel, snapshot.hrv.map { String(Int($0.rounded())) } ?? "—", low: hrvLow)
                fact("figure.walk", "lépés", snapshot.steps ?? "—")
                fact("moon", "alvás", sleep)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Az órád ekkor")
        }
        .padding(KV.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kvWell(radius: KV.rTile)
    }

    private func fact(_ symbol: String, _ label: String, _ value: String, low: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: symbol).font(.system(size: 14, weight: .regular)).foregroundStyle(KVHue.mist.ink)
            HStack(spacing: 3) {
                Text(value).font(KVType.numS).foregroundStyle(KV.ink).lineLimit(1).minimumScaleFactor(0.7)
                if low { KVTrend(way: .down, good: false, size: 10) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value)")
    }

    private var hrvLow: Bool {
        if let hrv = snapshot.hrv, let usual = snapshot.hrvUsual, hrv < usual { return true }
        return false
    }

    /// „HRV · lejjebb" when the reading is below the usual, else „HRV" (the kit's own rule).
    private var hrvLabel: String {
        if let hrv = snapshot.hrv, let usual = snapshot.hrvUsual, hrv < usual { return "HRV · lejjebb" }
        return "HRV"
    }

    /// „7ó 12p"; „—" when unknown.
    private var sleep: String {
        guard let m = snapshot.sleepMinutes else { return "—" }
        return "\(m / 60)ó \(m % 60)p"
    }
}

// MARK: - 02 · the day's average tiles

struct KVNaploAverageTile: View {
    let item: NaploDayAverage
    private static let moments = ["Reggel", "Délben", "Délután", "Este"]
    private static let initials = ["R", "Dé", "Du", "E"]

    private var hue: KVHue {
        switch item.id { case "energy": .honey; case "mood": .sage; case "stress": .clay; default: .lavender }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: KV.s8) {
            Text(item.title).kvLabel(hue.ink)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                KVNumber(text: item.day.map(naploOneDecimal) ?? "–", font: KVType.numL)
                if let v = item.versusWeek, let day = item.day, let week = item.week {
                    KVTrend(way: day - week >= 0.3 ? .up : (day - week <= -0.3 ? .down : .flat), good: v.good, size: 14)
                }
            }
            Spacer(minLength: KV.s4)
            HStack(alignment: .bottom, spacing: KV.s8) {
                ForEach(0..<4, id: \.self) { i in
                    let v = i < item.moments.count ? item.moments[i] : nil
                    VStack(spacing: 4) {
                        ZStack(alignment: .bottom) {
                            Capsule().fill(KV.well.opacity(0.55))
                            if let v {
                                Capsule().fill(hue.strong).frame(height: max(6, 34 * CGFloat(v) / 10))
                            }
                        }
                        .frame(width: 20, height: 34)
                        Text(Self.initials[i]).font(KVType.caption).foregroundStyle(v == nil ? KV.ink3 : KV.ink2)
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 176, alignment: .topLeading)
        .kvFlat(radius: KV.rTile, tint: hue.tint)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y)
    }

    private var a11y: String {
        var parts = ["\(item.title): napi átlag \(item.day.map { naploOneDecimal($0) + " a tízből" } ?? "nincs")"]
        if let v = item.versusWeek { parts.append(v.text) }
        for (m, v) in zip(Self.moments, item.moments) { parts.append("\(m) \(v.map(String.init) ?? "nincs")") }
        return parts.joined(separator: ", ")
    }
}

// MARK: - 03 · an action tile

/// A raised tile that opens a quick sheet.
struct KVNaploActionTile: View {
    let symbol: String
    let title: String
    let sub: String?
    let hue: KVHue
    let a11y: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: KV.s8) {
                Image(systemName: symbol).font(.system(size: 20, weight: .regular)).foregroundStyle(hue.ink)
                    .frame(height: 26, alignment: .leading)
                Spacer(minLength: 2)
                Text(title).font(KVType.callout).foregroundStyle(KV.ink).fixedSize(horizontal: false, vertical: true)
                if let sub { Text(sub).font(KVType.caption).foregroundStyle(KV.ink2) }
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .kvRaised(radius: KV.rTile, lift: 0.8)
            .contentShape(RoundedRectangle(cornerRadius: KV.rTile, style: .continuous))
        }
        .buttonStyle(.kvPress)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y)
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - 04 · A heted

/// One raised row to the weekly page: its title, the state of the week as a ring, the date range.
struct KVNaploHeted: View {
    let store: AHetedStore
    let onOpen: () -> Void
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?

    var body: some View {
        let steps = store.steps(hasHeti: ahHasHeti(store, testadatok))
        let done = store.done(hasHeti: ahHasHeti(store, testadatok))
        Button(action: onOpen) {
            HStack(spacing: KV.s16) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(store.current?.memoir?.title ?? (store.isDone ? "Lezártad a hetet" : "A múlt heted egy helyen"))
                        .font(KVType.bodyStrong).foregroundStyle(KV.ink).lineLimit(2).multilineTextAlignment(.leading)
                    Text(store.range).font(KVType.caption).foregroundStyle(KV.ink3)
                }
                Spacer(minLength: 8)
                if steps > 0 {
                    KVRing(value: store.isDone ? 1 : Double(done) / Double(steps), hue: .mist, size: 48, line: 6) {
                        if store.isDone {
                            Image(systemName: "checkmark").font(.system(size: 14, weight: .semibold)).foregroundStyle(KV.ink)
                        } else {
                            Text("\(done)/\(steps)").font(KVType.caption).foregroundStyle(KV.ink)
                                .minimumScaleFactor(0.6).lineLimit(1)
                        }
                    }
                }
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(KV.ink3)
            }
            .padding(KV.s16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .kvRaised(radius: KV.rTile, lift: 0.8)
            .contentShape(RoundedRectangle(cornerRadius: KV.rTile, style: .continuous))
        }
        .buttonStyle(.kvPress)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(steps: steps, done: done))
        .accessibilityHint("Megnyitja a heted")
        .accessibilityAddTraits(.isButton)
    }
}

extension KVNaploHeted {
    fileprivate func spoken(steps: Int, done: Int) -> String {
        let title: String = store.current?.memoir?.title ?? (store.isDone ? "Lezártad a hetet" : "A múlt heted egy helyen")
        var text = "A heted · " + store.range + ". " + title
        if steps > 0 { text += store.isDone ? ". Kész." : ". \(done) a \(steps)-ből." }
        return text
    }
}

// MARK: - 05 · an automatic row

/// A read-only row of the automatic numbers: a pressed-in glyph disc, the title over its value, an optional ring.
struct KVNaploAutoRow: View {
    let symbol: String
    let title: String
    let value: String
    var valueColor: Color = KV.ink2
    var ring: Double? = nil
    var ringHue: KVHue = .mist
    var chevron = false
    /// The direction against the usual, as an arrow coloured good / bad.
    var trend: (KVTrend.Way, Bool?)? = nil
    let a11y: String

    var body: some View {
        HStack(spacing: KV.s12) {
            Image(systemName: symbol).font(.system(size: 17, weight: .regular)).foregroundStyle(ringHue.ink)
                .frame(width: 40, height: 40).kvWell(radius: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(KVType.caption).foregroundStyle(KV.ink2)
                HStack(spacing: 6) {
                    Text(value).font(KVType.numS).foregroundStyle(valueColor).fixedSize(horizontal: false, vertical: true)
                    if let trend { KVTrend(way: trend.0, good: trend.1) }
                }
            }
            Spacer(minLength: 8)
            if let ring { KVRing(value: ring, hue: ringHue, size: 38, line: 5) { EmptyView() } }
            if chevron { Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(KV.ink3) }
        }
        .padding(.horizontal, KV.s12)
        .padding(.vertical, KV.s8)
        .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y)
    }
}
