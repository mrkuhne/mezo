import SwiftUI
import BoopCore
import BoopDesign

/// ATLAS · Fényasztal (mezo-r36n9.434): **Napló** on the light table. The wiring is `NaploPage`'s own (stores, loads,
/// the catch-up cover, the calendar sheet, the keyboard bar); this is only its second composition: the journal hologram
/// with the day's three averages beside it, the doors to the rooms Napló opens, then the day as a wall of instruments —
/// the four check-ins, the averages, A heted, the manual log, the journal lines and the automatic numbers.
extension NaploPage {
    private var faDayId: String { selected ?? env?.today ?? maDayString(Date()) }
    private var faDayDate: Date { faDate(faDayId) ?? Date() }

    var faBody: some View {
        let today = env.flatMap { faDate($0.today) } ?? Date()
        return FAPage(page: "Napló", day: faDayDate,
                      week: faWeek(of: faDayDate, today: today, mark: { id in
                          guard let env else { return .none }
                          return NaploWeek.hasEntry(env.ledger.ledger(for: id)) ? .done : .none
                      }),
                      onPick: { pick(maDayString($0)) },
                      onWeek: { step in if let env { pick(NaploWeek.shift(faDayId, weeks: step, today: env.today)) } },
                      onCalendar: { if env != nil { calendarOpen = true } },
                      onRefresh: { await refresh() },
                      controls: { EmptyView() }) { proxy in
            if let env { faContent(env, proxy) } else { faLoading(proxy) }
        }
        .task { faArrived = true }
    }

    // MARK: - The day

    @ViewBuilder private func faContent(_ env: RitmusEnvironment, _ proxy: ScrollViewProxy) -> some View {
        let d = day(env)
        let isToday = d == env.today
        let ledger = env.ledger.ledger(for: d)
        let brief = isToday ? morning?.brief : pastBrief
        let moments = DayFour.build(date: d, today: env.today, checkIns: ledger.checkIns, closed: ledger.close != nil,
                                    now: BoopClock.now(), calendar: env.calendar)
        let averages = NaploDayAverages.build(
            day: ledger.checkIns,
            previous: NaploDayAverages.previousDays(d).map { env.ledger.ledger(for: $0).checkIns })
        faStage(proxy, env: env, day: d, isToday: isToday, moments: moments)
        FADoors(doors: faDoors(day: d, isToday: isToday, ledger: ledger, moments: moments))
        if !averages.isEmpty { faDailyAverage(averages).faArrive(0, shown: faArrived).padding(.horizontal, FA.margin) }
        VStack(spacing: FA.gap) {
            if !isToday, let review = dayReviews?.review(for: d) {
                faReview(review).faArrive(0, shown: faArrived)
            }
            FANaploFourPanel(
                moments: moments, calendar: env.calendar, checkIns: ledger.checkIns,
                detail: { c in
                    AnyView(VKCheckInDetail(heading: "\(CheckinDone.slotName(c.slot).uppercased()) · \(CheckinFlow.clock(c.capturedAt, env.calendar))",
                                            pending: env.showsPending(c, date: d), answers: CheckinDone.answers(c), note: c.note,
                                            snapshot: CheckinDone.figures(c)))
                },
                onNow: { slot in openPick(.cover(slot == "20:00" ? .este : .checkin)) },
                onCatchUp: { slot in catchUpCover = NaploFourCover(date: d, slot: slot) },
                onNew: isToday ? { openPick(.cover(.checkin)) } : nil)
                .id("checkin").faArrive(1, shown: faArrived)
            if !averages.isEmpty { FANaploAveragePanel(items: averages).faArrive(2, shown: faArrived) }
            if let aHeted {
                FANaploHetedPanel(store: aHeted, onOpen: onHeted).id("heted").faArrive(3, shown: faArrived)
            }
            faManual(env, day: d, isToday: isToday).id("manual").faArrive(4, shown: faArrived)
            faJournal(env, ledger: ledger, isToday: isToday).id("journal").faArrive(5, shown: faArrived)
            faAuto(env, day: d, brief: brief?.date == d ? brief : nil).id("auto").faArrive(6, shown: faArrived)
        }
        .padding(.horizontal, FA.margin)
    }

    /// The first load: the same stage with its cells waiting, bones for the wall, and A heted when it exists.
    @ViewBuilder private func faLoading(_ proxy: ScrollViewProxy) -> some View {
        FAHoloStage(left: faWaitingCallouts(["06:30", "10:00"]), right: faWaitingCallouts(["14:00", "20:00"]), waiting: true) {
            FADayArc(stations: Self.faSlots.map { FAStation($0.slot, position: $0.pos, state: .upcoming) }, now: nil, value: "–",
                     paused: scenePhase != .active)
        }
        .padding(.horizontal, FA.margin)
        VStack(spacing: FA.gap) {
            VStack(spacing: FA.gap) {
                FASkeletonPanel("A nap négy bejelentkezése", icon: "checkmark.circle", lines: 4)
                FASkeletonPanel("Kézi rögzítés", icon: "slider.horizontal.3", lines: 4)
                FASkeletonPanel("Bejegyzések", icon: "square.and.pencil", lines: 3)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Töltöm a naplódat")
            if let aHeted { FANaploHetedPanel(store: aHeted, onOpen: onHeted) }
        }
        .padding(.horizontal, FA.margin)
    }

    // MARK: - Stage

    private static let faSlots: [(slot: String, title: String, pos: Double)] =
        [("06:30", "Reggel", 0.12), ("10:00", "Délben", 0.38), ("14:00", "Délután", 0.62), ("20:00", "Este", 0.88)]

    private func faWaitingCallouts(_ slots: [String]) -> [FACallout] {
        Self.faSlots.filter { slots.contains($0.slot) }
            .map { FACallout($0.slot, title: $0.title, value: nil, anchor: FADayArc.anchor($0.pos)) }
    }

    private func faStage(_ proxy: ScrollViewProxy, env: RitmusEnvironment, day d: String, isToday: Bool,
                         moments: [DayFour.Moment]) -> some View {
        let done = moments.filter { if case .done = $0.state { true } else { false } }.count
        let open = moments.first { $0.state == .now }
        let stations: [FAStation] = moments.map { m in
            let st: FAStationState = switch m.state {
            case .done: .done
            case .now: .open
            case .missed: .missed
            case .upcoming: .upcoming
            }
            return FAStation(m.slot, position: Self.faSlots.first { $0.slot == m.slot }?.pos ?? 0.5, state: st)
        }
        var now: Double?
        if isToday {
            let c = env.calendar.dateComponents([.hour, .minute], from: BoopClock.now())
            let minutes = Double((c.hour ?? 0) * 60 + (c.minute ?? 0))
            now = max(0, min((minutes - 360) / (18 * 60), 1))
        }
        func callout(_ m: DayFour.Moment) -> FACallout {
            let pos = Self.faSlots.first { $0.slot == m.slot }?.pos ?? 0.5
            let anchor = FADayArc.anchor(pos)
            switch m.state {
            case .done(let time, _):
                return FACallout(m.slot, title: m.title, value: "kész", caption: naploTime(time, calendar: env.calendar) + "-kor",
                                 tone: .ok, anchor: anchor, hint: "Lejjebb görget a válaszaidhoz") {
                    FAHaptics.tap()
                    withAnimation(reduceMotion ? nil : FAMotion.nav) { proxy.scrollTo("checkin", anchor: .top) }
                }
            case .now:
                return FACallout(m.slot, title: m.title, value: "most", caption: "megnyitom", anchor: anchor,
                                 hint: "Elindítja a \(m.title.lowercased())i bejelentkezést") {
                    FAHaptics.tap(); openPick(.cover(m.slot == "20:00" ? .este : .checkin))
                }
            case .missed(let catchUp):
                return FACallout(m.slot, title: m.title, value: "kimaradt", caption: catchUp ? "pótlom" : nil, tone: .warm,
                                 anchor: anchor, hint: catchUp ? "Pótló bejelentkezést indít" : nil,
                                 action: catchUp ? { FAHaptics.tap(); catchUpCover = NaploFourCover(date: d, slot: m.slot) } : nil)
            case .upcoming(let when):
                return FACallout(m.slot, title: m.title, value: when, anchor: anchor)
            }
        }
        return FAHoloStage(left: moments.prefix(2).map(callout), right: moments.suffix(2).map(callout)) {
            FADayArc(stations: stations, now: now, value: "\(done)/4",
                     caption: open.map { "\($0.title) nyitva" } ?? (done == 4 ? "kész" : nil), paused: scenePhase != .active)
        }
        .padding(.horizontal, FA.margin)
    }

    /// The old three score cells, as a panel of light columns: the day's average of each answer on its 0–10 scale.
    private func faDailyAverage(_ averages: [NaploDayAverage]) -> some View {
        let keys: [(key: String, title: String)] = [("energy", "Energia"), ("mood", "Hangulat"), ("stress", "Feszültség")]
        return FAPanel("Napi átlag", icon: "chart.xyaxis.line") {
            FAColumns(keys.map { k in
                let a = averages.first { $0.id == k.key }
                return FAColumn(k.key, title: k.title, value: a?.day, max: 10, display: a?.day.map(naploOneDecimal),
                                tone: a?.versusWeek.map { $0.good ? FATone.normal : FATone.warm } ?? .normal)
            })
        }
    }

    // MARK: - Doors

    private func faDoors(day d: String, isToday: Bool, ledger: DayLedger, moments: [DayFour.Moment]) -> [FADoor] {
        var out: [FADoor] = []
        if isToday {
            let open = moments.first { $0.state == .now }
            let done = moments.filter { if case .done = $0.state { true } else { false } }.count
            out.append(FADoor(id: "checkin", title: "Bejelentkezés", icon: "checkmark.circle", value: "\(done)/4",
                              note: open.map { "\($0.title) nyitva" } ?? "nincs nyitott", image: "fa-tile-checkin",
                              hint: "Elindítja a bejelentkezést") {
                openPick(.cover(open?.slot == "20:00" ? .este : .checkin))
            })
            out.append(FADoor(id: "este", title: "Esti zárás", icon: "moon.stars", note: ledger.close != nil ? "lezárva" : nil,
                              image: "fa-tile-este", hint: "Megnyitja az esti zárást") { openPick(.cover(.este)) })
        }
        if let aHeted {
            out.append(FADoor(id: "heted", title: "A heted", icon: "calendar.day.timeline.left",
                              note: aHeted.cardOpen ? "vár rád" : "heti összegzés", image: "fa-tile-heted",
                              hint: "Megnyitja a heti összegzést", action: onHeted))
        }
        out.append(FADoor(id: "iras", title: "Naplóírás", icon: "square.and.pencil", note: "hosszabb bejegyzés", image: "fa-tile-iras",
                          hint: "Megnyitja a naplóíró lapot") { openPick(.quick(.journal)) })
        return out
    }

    // MARK: - Atlas a napról

    private func faReview(_ r: DayReview) -> some View {
        FAPanel("Atlas a napról", icon: "sparkle", style: .active) {
            VStack(alignment: .leading, spacing: 10) {
                if !r.chips.isEmpty {
                    NapErtekelesFlow(spacing: 6) {
                        ForEach(r.chips, id: \.self) { chip in
                            FAChip(chip.label, tone: chip.tone == .good ? .ok : chip.tone == .watch ? .warm : .normal)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(r.chips.map(\.label).joined(separator: ", "))
                }
                Text(r.good).font(FAFont.body).foregroundStyle(FA.ink).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                if let next = r.next {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Másnapra").faMicro(FA.light)
                        Text(next).font(FAFont.body).foregroundStyle(FA.ink2).lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    // MARK: - Kézi rögzítés

    private func faManual(_ env: RitmusEnvironment, day d: String, isToday: Bool) -> some View {
        let _ = env.marksTick   // redraw on every tap and server read
        let counts = env.dayMarks.counts(day: d)
        let water = etel.day.map { (ml: Int($0.consumed.water.rounded()), target: Int($0.targets.water.rounded())) }
        let canWrite = Self.markWritable(d, today: env.today)
        return FAPanel(isToday ? "Kézi rögzítés" : "Kézi rögzítés · ezen a napon", icon: "slider.horizontal.3") {
            VStack(spacing: 0) {
                FANaploRow(icon: "drop", title: "Víz",
                           value: water.map { w in w.target > 0 ? "\(naploWater(w.ml)) / \(naploWater(w.target))" : naploWater(w.ml) }
                               ?? (etel.dayProblem != nil ? "most nem elérhető" : "–"),
                           a11y: water.map { "Víz: \(naploWater($0.ml))" + ($0.target > 0 ? ", a cél \(naploWater($0.target))" : "") }
                               ?? "Víz: nincs adat") {
                    if water != nil {
                        Button { FAHaptics.tap(); Task { markNote = await etel.addWater(200) } } label: { Text("+2 dl") }
                            .buttonStyle(.faSecondary)
                            .accessibilityLabel("Két deci víz hozzáadása")
                    }
                }
                faMarkRow(env, .caffeine, day: d, count: counts[.caffeine], canWrite: canWrite)
                faMarkRow(env, .alcohol, day: d, count: counts[.alcohol], canWrite: canWrite)
                if isToday {
                    Button { FAHaptics.tap(); openPick(.quick(.supplements)) } label: {
                        FANaploRow(icon: "pills", title: "Kiegészítők", value: "mai adagok", a11y: "Kiegészítők") { FANaploChevron() }
                    }
                    .buttonStyle(FAPressStyle())
                    .accessibilityHint("Megnyitja a mai adagokat")
                }
                Button { FAHaptics.tap(); openPick(.quick(.sport)) } label: {
                    FANaploRow(icon: "figure.run", title: "Sport rögzítése", value: nil, a11y: "Sport rögzítése", last: true) { FANaploChevron() }
                }
                .buttonStyle(FAPressStyle())
                .accessibilityHint("Megnyitja a sportrögzítőt")
                if let markNote {
                    Text(markNote).font(FAFont.caption).foregroundStyle(FA.warm)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
                        .accessibilityAddTraits(.updatesFrequently)
                }
            }
        }
    }

    private func faMarkRow(_ env: RitmusEnvironment, _ kind: DayMarkKind, day d: String, count: Int?, canWrite: Bool) -> some View {
        let (icon, title, unit, one): (String, String, String, String) = switch kind {
        case .caffeine: ("cup.and.heat.waves", "Koffein", "csésze", "Egy csésze")
        case .alcohol: ("wineglass", "Alkohol", "ital", "Egy ital")
        }
        let c = count ?? 0
        return FANaploRow(icon: icon, title: title, value: count.map { "\($0) \(unit)" } ?? "– \(unit)",
                          valueDim: count == nil, a11y: "\(title): \(c) \(unit)") {
            if canWrite {
                FAStepper(value: count.map(String.init) ?? "–", canDecrease: c > 0,
                          decreaseLabel: "\(one) levonása", increaseLabel: "\(one) hozzáadása",
                          onDecrease: { Task { await mark(env, kind, delta: -1, day: d) } },
                          onIncrease: { Task { await mark(env, kind, delta: 1, day: d) } })
            }
        }
    }

    // MARK: - Bejegyzések

    private func faJournal(_ env: RitmusEnvironment, ledger: DayLedger, isToday: Bool) -> some View {
        let shown = ledger.journal.filter { !($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .sorted { $0.capturedAt > $1.capturedAt }
        let words = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        return FAPanel(isToday ? "Mai bejegyzések" : "Bejegyzések", icon: "square.and.pencil",
                       trailing: shown.isEmpty ? nil : "\(shown.count) sor") {
            VStack(alignment: .leading, spacing: 12) {
                if isToday {
                    TextField("", text: $draft, prompt: Text("Mi történt ma?").foregroundStyle(FA.ink3), axis: .vertical)
                        .lineLimit(2...6)
                        .font(FAFont.body).foregroundStyle(FA.ink)
                        .focused($typing)
                        .padding(12)
                        .background {
                            let shape = RoundedRectangle(cornerRadius: FA.rCell, style: .continuous)
                            shape.fill(FA.cell).overlay { shape.strokeBorder(typing ? FA.lineStrong : FA.line, lineWidth: 1) }
                        }
                        .accessibilityLabel("Napló sor")
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) { faJournalActions(env, words: words) }
                        VStack(spacing: 8) { faJournalActions(env, words: words) }
                    }
                } else {
                    Button { FAHaptics.tap(); openPick(.quick(.journal)) } label: { Label("Hozzáírás", systemImage: "square.and.pencil") }
                        .buttonStyle(.faSecondary)
                        .accessibilityHint("Megnyitja a naplóíró lapot")
                }
                if let journalProblem { Text(journalProblem).font(FAFont.caption).foregroundStyle(FA.alert) }
                if shown.isEmpty {
                    Text(isToday ? "Ma még nincs napló-sor." : "Erre a napra nincs napló-sor.")
                        .font(FAFont.caption).foregroundStyle(FA.ink3)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(shown) { line in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text(naploTime(line.capturedAt, calendar: env.calendar))
                                    .font(FAFont.num(13, .regular, relativeTo: .footnote)).monospacedDigit().foregroundStyle(FA.light)
                                Text(line.text ?? "").font(FAFont.body).foregroundStyle(FA.ink).lineSpacing(2)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                                if line.pending {
                                    Image(systemName: "icloud.slash").font(.footnote).foregroundStyle(FA.ink3)
                                        .accessibilityLabel("Még nincs elküldve")
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private func faJournalActions(_ env: RitmusEnvironment, words: String) -> some View {
        Button { FAHaptics.tap(); Task { await saveJournal(env) } } label: {
            Label(saving ? "Mentés…" : "Mentés", systemImage: "checkmark")
        }
        .buttonStyle(.fa(words.isEmpty ? .secondary : .primary))
        .disabled(words.isEmpty || saving)
        Button { FAHaptics.tap(); openPick(.quick(.journal)) } label: { Label("Másik napra", systemImage: "calendar") }
            .buttonStyle(.faSecondary)
            .accessibilityHint("Megnyitja a hosszabb naplóíró lapot")
    }

    // MARK: - Automatikus

    private func faAuto(_ env: RitmusEnvironment, day d: String, brief: Brief?) -> some View {
        let n = numbers(env, day: d, brief: brief)
        let loading = brief == nil
        let stressWord: String? = n.stress.flatMap { s in
            switch s.tone {
            case .worse: "magasabb a szokottnál"
            case .better: "alacsonyabb a szokottnál"
            case .neutral: s.baseline == nil ? nil : "a szokott szinten"
            }
        }
        let stressTone: FATone = switch n.stress?.tone { case .worse: .warm; case .better: .ok; default: .normal }
        let kajaValue = n.kaja.map { "\($0) / 100" }
            ?? (kaja?.locked == true ? "még zárva" : (etel.day != nil || etel.dayProblem != nil ? "nincs pontszám" : "–"))
        return FAPanel("Automatikus", icon: "waveform.path.ecg", trailing: "Egészség") {
            VStack(spacing: 0) {
                FANaploRow(icon: "figure.walk", title: "Lépés",
                           value: n.steps.map { "\(naploGrouped($0)) / \(naploGrouped(n.stepsGoal))" } ?? (loading ? "–" : "nincs adat"),
                           valueDim: n.steps == nil,
                           a11y: n.steps.map { "Lépés: \($0), a cél \(n.stepsGoal)" } ?? "Lépés: nincs adat") {
                    if let steps = n.steps { FANaploRing(Double(steps) / Double(max(n.stepsGoal, 1))) }
                }
                Button { FAHaptics.tap(); onTab(.edzes) } label: {
                    FANaploRow(icon: "dumbbell", title: "Edzés",
                               value: n.edzes.map { "\($0) perc" } ?? (brief?.day.session.map { _ in "tervezett" } ?? "0 perc"),
                               valueDim: n.edzes == nil,
                               a11y: "Edzés: " + (n.edzes.map { "\($0) perc" } ?? "nincs kész edzés")) { FANaploChevron() }
                }
                .buttonStyle(FAPressStyle())
                .accessibilityHint("Megnyitja az Edzés oldalt")
                FANaploRow(icon: "heart", title: "Kardió", value: n.kardio.map { "\($0) perc" } ?? "0 perc",
                           valueDim: n.kardio == nil, a11y: "Kardió: \(n.kardio ?? 0) perc") {}
                FANaploRow(icon: "waveform.path.ecg", title: "Stressz",
                           value: n.stress.map { s in ["\(s.value) / 10", stressWord].compactMap { $0 }.joined(separator: " · ") }
                               ?? "nincs bejelentkezés",
                           valueTone: stressTone, valueDim: n.stress == nil,
                           a11y: "Stressz: " + (n.stress.map { "\($0.value) a tízből" + (stressWord.map { ", \($0)" } ?? "") }
                                                ?? "nincs bejelentkezés")) {}
                FANaploRow(icon: "fork.knife", title: "Kaja-pontszám", value: kajaValue, valueDim: n.kaja == nil,
                           a11y: n.kaja.map { "Kaja-pontszám: \($0) a százból" } ?? "Kaja-pontszám: nincs még", last: true) {
                    if let k = n.kaja { FANaploRing(Double(k) / 100) }
                }
            }
        }
    }
}

// MARK: - Pieces

/// One line of a Napló panel: a thin glyph, the name, its value under it, and the accessory on the right.
private struct FANaploRow<Accessory: View>: View {
    let icon: String
    let title: String
    let value: String?
    var valueTone: FATone = .normal
    var valueDim = false
    let a11y: String
    var last = false
    var accessory: Accessory

    init(icon: String, title: String, value: String?, valueTone: FATone = .normal, valueDim: Bool = false, a11y: String,
         last: Bool = false, @ViewBuilder accessory: () -> Accessory) {
        self.icon = icon; self.title = title; self.value = value; self.valueTone = valueTone; self.valueDim = valueDim
        self.a11y = a11y; self.last = last; self.accessory = accessory()
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 17, weight: .light)).foregroundStyle(FA.light)
                .frame(width: 24).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(FAFont.title).foregroundStyle(FA.ink).fixedSize(horizontal: false, vertical: true)
                if let value {
                    Text(value).font(FAFont.caption).monospacedDigit()
                        .foregroundStyle(valueDim ? FA.ink3 : (valueTone == .normal ? FA.ink2 : valueTone.color))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 6)
            accessory
        }
        .frame(minHeight: 50)
        .contentShape(.rect)
        .overlay(alignment: .bottom) { if !last { Rectangle().fill(FA.lineSoft).frame(height: 1) } }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(a11y)
    }
}

private struct FANaploChevron: View {
    var body: some View {
        Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(FA.light)
            .frame(width: 30, height: 30).accessibilityHidden(true)
    }
}

private struct FANaploRing: View {
    let fraction: Double
    init(_ fraction: Double) { self.fraction = fraction }
    var body: some View {
        FARing(value: fraction, lineWidth: 3) { EmptyView() }
            .frame(width: 30, height: 30).accessibilityHidden(true)
    }
}

/// „A nap négy bejelentkezése": the four moments as cells (done, open, missed with its catch-up, still ahead), the open
/// one's big button, and a done one's answers opening right under them. Past days read only.
private struct FANaploFourPanel: View {
    let moments: [DayFour.Moment]
    let calendar: Calendar
    let checkIns: [LedgerCheckIn]
    let detail: (LedgerCheckIn) -> AnyView
    let onNow: (String) -> Void
    let onCatchUp: (String) -> Void
    var onNew: (() -> Void)?
    @State private var selected: String?
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let symbol = ["06:30": "sunrise", "10:00": "sun.max", "14:00": "sun.haze", "20:00": "moon.stars"]
    private var done: Int { moments.filter { if case .done = $0.state { true } else { false } }.count }
    private var open: DayFour.Moment? { moments.first { $0.state == .now } }

    var body: some View {
        FAPanel("A nap négy bejelentkezése", icon: "checkmark.circle", trailing: "\(done) / 4 kész",
                style: open == nil ? .standard : .active) {
            VStack(alignment: .leading, spacing: 12) {
                let columns = type.isAccessibilitySize
                    ? [GridItem(.flexible(), alignment: .top), GridItem(.flexible(), alignment: .top)]
                    : Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .top), count: 4)
                LazyVGrid(columns: columns, spacing: 10) { ForEach(moments) { cell($0) } }
                if let slot = selected, let c = checkIns.filter({ $0.slot == slot }).max(by: { $0.capturedAt < $1.capturedAt }) {
                    detail(c).transition(.opacity)
                } else if done > 0 {
                    Text("Koppints egy kész bejelentkezésre a válaszaidért.").font(FAFont.caption).foregroundStyle(FA.ink3)
                }
                if let open {
                    Button { FAHaptics.tap(); onNow(open.slot) } label: {
                        Label("Most kitöltöm · \(open.title)", systemImage: "arrow.right")
                    }
                    .buttonStyle(.fa(.primary, wide: true))
                    .accessibilityHint("Elindítja a \(open.title.lowercased())i bejelentkezést")
                } else if let onNew {
                    Button { FAHaptics.tap(); onNew() } label: { Label("Új bejelentkezés", systemImage: "plus") }
                        .buttonStyle(.fa(.secondary, wide: true))
                        .accessibilityHint("Új bejelentkezést indít")
                }
            }
        }
        .animation(reduceMotion ? nil : FAMotion.component, value: selected)
    }

    @ViewBuilder private func cell(_ m: DayFour.Moment) -> some View {
        let isDone: Bool = { if case .done = m.state { true } else { false } }()
        if isDone {
            Button { FAHaptics.select(); selected = selected == m.slot ? nil : m.slot } label: { face(m) }
                .buttonStyle(FAPressStyle())
                .accessibilityLabel(a11y(m))
                .accessibilityHint(selected == m.slot ? "Elrejti a válaszokat" : "Megmutatja a válaszaidat")
        } else if case .missed(true) = m.state {
            VStack(spacing: 4) {
                face(m).accessibilityElement(children: .ignore).accessibilityLabel(a11y(m))
                Button { FAHaptics.tap(); onCatchUp(m.slot) } label: {
                    Text("Pótlom").font(FAFont.micro).tracking(0.6).textCase(.uppercase)
                        .padding(.horizontal, 6).frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(FAButtonStyle(.ghost))
                .accessibilityLabel("Pótlom: \(m.title)")
                .accessibilityHint("Pótló bejelentkezést indít")
            }
        } else {
            face(m).accessibilityElement(children: .ignore).accessibilityLabel(a11y(m))
        }
    }

    private func face(_ m: DayFour.Moment) -> some View {
        let isNow = m.state == .now
        let isDone: Bool = { if case .done = m.state { true } else { false } }()
        let isMissed: Bool = { if case .missed = m.state { true } else { false } }()
        return VStack(spacing: 5) {
            ZStack {
                Circle().fill(isDone ? FA.cellLit : FA.cell)
                if isNow {
                    Circle().strokeBorder(FA.lineStrong, lineWidth: 1.6).shadow(color: FA.glow(0.6), radius: 6)
                } else if isMissed {
                    Circle().strokeBorder(FA.line, style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
                } else {
                    Circle().strokeBorder(isDone ? FA.line : FA.lineSoft, lineWidth: 1)
                }
                if selected == m.slot { Circle().strokeBorder(FA.lightHi, lineWidth: 1).padding(-4) }
                Image(systemName: Self.symbol[m.slot] ?? "circle").font(.system(size: 19, weight: .light))
                    .foregroundStyle(isDone ? FA.lightHi : isNow ? FA.light : FA.ink3)
                if isDone {
                    Image(systemName: "checkmark").font(.system(size: 8, weight: .heavy)).foregroundStyle(FA.onLight)
                        .frame(width: 15, height: 15).background(FA.ok, in: .circle)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                }
            }
            .frame(width: 50, height: 50)
            .accessibilityHidden(true)
            Text(m.title).font(FAFont.title).foregroundStyle(isDone || isNow ? FA.ink : FA.ink2)
                .lineLimit(1).minimumScaleFactor(0.7)
            switch m.state {
            case .done(let time, let energy):
                Text(naploTime(time, calendar: calendar) + (energy.map { "\nenergia \($0)" } ?? ""))
                    .font(FAFont.caption).foregroundStyle(FA.ink2).multilineTextAlignment(.center)
            case .missed:
                Text("kimaradt").font(FAFont.caption).foregroundStyle(FA.ink3)
            case .now:
                Text("most").font(FAFont.caption).foregroundStyle(FA.light)
            case .upcoming(let when):
                Text(when).font(FAFont.caption).foregroundStyle(FA.ink3).multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44)
        .contentShape(.rect)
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

/// „A napod átlaga": one answer at a time (Energia · Hangulat · Feszültség · Test) — the day's average, how it sits
/// against the last seven days, and the four moments as small dials.
private struct FANaploAveragePanel: View {
    let items: [NaploDayAverage]
    @State private var pick = ""

    var body: some View {
        let a = items.first { $0.id == pick } ?? items[0]
        FAPanel("A napod átlaga", icon: "chart.xyaxis.line") {
            VStack(alignment: .leading, spacing: 12) {
                if items.count > 1 {
                    FASegmented(items.map { FASegmented<String>.Option($0.id, $0.title) },
                                selection: Binding(get: { a.id }, set: { pick = $0 }))
                }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    FAReadout(a.day.map(naploOneDecimal) ?? "–", unit: "/ 10 · napi átlag", size: 40)
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
                if let v = a.versusWeek {
                    Text(v.text).font(FAFont.bodyStrong).foregroundStyle(v.good ? FA.ok : FA.warm)
                        .fixedSize(horizontal: false, vertical: true)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 8, alignment: .top)], spacing: 10) {
                    ForEach(Array(zip(NaploAverageCarousel.moments, a.moments).enumerated()), id: \.offset) { _, p in
                        VStack(spacing: 3) {
                            FAGauge(value: p.1.map { Double($0) / 10 }, tone: p.1 == nil ? .nodata : .normal, lineWidth: 4, ticks: false) {
                                Text(p.1.map(String.init) ?? "–").font(FAFont.num(17, .regular, relativeTo: .body)).monospacedDigit()
                                    .foregroundStyle(p.1 == nil ? FA.ink3 : FA.ink)
                            }
                            .frame(width: 52, height: 52)
                            Text(p.0.title).faMicro(p.1 == nil ? FA.ink3 : FA.ink2).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(p.0.title): \(p.1.map(String.init) ?? "nincs")")
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// „A heted": the weekly summary's title or state, its range, and how far the questions are — one tap into it.
private struct FANaploHetedPanel: View {
    let store: AHetedStore
    let onOpen: () -> Void
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?

    var body: some View {
        let hasHeti = ahHasHeti(store, testadatok)
        let steps = store.steps(hasHeti: hasHeti)
        let done = store.done(hasHeti: hasHeti)
        let title = store.current?.memoir?.title ?? (store.isDone ? "Lezártad a hetet" : "A múlt heted egy helyen")
        Button { FAHaptics.tap(); onOpen() } label: {
            FAPanel("A heted", icon: "calendar.day.timeline.left", trailing: store.range, arrow: true) {
                HStack(spacing: 12) {
                    Text(title).font(FAFont.headline).foregroundStyle(FA.ink).multilineTextAlignment(.leading)
                        .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    if steps > 0 {
                        FARing(value: store.isDone ? 1 : Double(done) / Double(steps), tone: store.isDone ? .ok : .normal) {
                            Text(store.isDone ? "kész" : "\(done)/\(steps)").font(FAFont.num(13, .regular, relativeTo: .footnote))
                                .monospacedDigit().foregroundStyle(FA.ink).lineLimit(1).minimumScaleFactor(0.6)
                        }
                        .frame(width: 50, height: 50)
                    }
                }
            }
        }
        .buttonStyle(FAPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A heted, \(store.range). \(title)\(steps > 0 ? (store.isDone ? ". Kész" : ". \(done) a \(steps)-ból") : "")")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Megnyitja a heted")
    }
}
