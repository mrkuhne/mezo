import SwiftUI
import BoopCore
import BoopDesign

/// The Edzés tab's face in the Menta look — a drop-in for `EdzesFulView`: the same model and the same 15 actions,
/// so `EdzesRoom` keeps the one `EdzesStore`, the player, the Live Activity and every cover. This view only draws
/// and calls the closures; it fetches nothing.
///
/// Glance: the selected day's card as the hero (its object by kind, the one primary pill), then three tiles
/// (Kardió, Izom, Sport). Explore: the week, the mezociklus, the load bars, the muscles, the sport rows, the doors.
/// The day is the shared `MentaDay` (header strip + calendar); every change is handed to `actions.pickDay`.
struct MentaEdzesFace: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions

    @Environment(MentaDay.self) private var day

    private var shown: EdzesFulModel {
        #if DEBUG
        if let v = EdzesFulFixture.asked { return EdzesFulFixture.model(v) }
        #endif
        return model
    }

    var body: some View {
        let m = shown
        MTPage(tab: .edzes, marks: marks(m), allowsFuture: true) {
            hero(m).mtMargin().mtAppear(0)
            if m.today.kind != .loading && m.today.kind != .unreachable {
                tiles(m).mtMargin().mtAppear(1)
            }
            if let age = m.ageText {
                MTProblem(kind: .notice, text: "Mentett állapotot látsz, \(age) frissült.").mtMargin()
            }
            weekBlock(m).mtMargin().mtAppear(2)
            mezoBlock(m).mtMargin().mtAppear(3)
            loadBlock(m).mtMargin().mtAppear(4)
            musclesBlock(m).mtMargin().mtAppear(5)
            sportBlock(m).mtMargin().mtAppear(6)
            doors(m).mtMargin().mtAppear(7)
        }
        // The shared day drives the room's own day logic (its `fulDay`): the header strip and calendar write
        // `MentaDay`, the room reads it through the one action.
        .onChange(of: day.pickedKey, initial: true) { _, _ in actions.pickDay(day.key) }
    }

    // MARK: - header marks

    private func marks(_ m: EdzesFulModel) -> [String: MTInk] {
        var out: [String: MTInk] = [:]
        for d in m.week {
            let ink = ink(for: d.gym != .rest ? d.gym : d.sport, sport: d.gym == .rest)
            if let ink { out[d.date] = ink }
        }
        return out
    }

    /// done = leaf (gym) / sky (sport only), planned = peach, missed = berry, rest = no mark.
    private func ink(for mark: EdzesFulDay.Mark, sport: Bool) -> MTInk? {
        switch mark {
        case .done: sport ? .sky : .leaf
        case .planned: .peach
        case .missed: .berry
        case .rest: nil
        }
    }

    // MARK: - hero

    @ViewBuilder private func hero(_ m: EdzesFulModel) -> some View {
        let t = m.today
        switch t.kind {
        case .loading:
            MTSkeletonSlab(lines: 2, tall: true)
        case .unreachable:
            MTProblem(kind: .offline, text: t.line ?? "Most nem érem el az edzéstervedet. Amit rögzítettél, megvár.")
        default:
            MTHero(eyebrow: eyebrow(t).isEmpty ? nil : eyebrow(t), lead: lead(t), title: t.title, text: t.focus ?? t.line,
                   object: object(t, m), objectSize: 150) {
                heroFoot(t, m)
            }
        }
    }

    private func eyebrow(_ t: EdzesFulToday) -> String {
        // the lead („Mai edzés,”) already says what today is, so the lifting day's eyebrow keeps only the week/day badge
        (t.kind == .workout ? [t.badge] : [t.label, t.badge]).compactMap { $0 }.joined(separator: " · ")
    }

    private func lead(_ t: EdzesFulToday) -> String {
        switch t.kind {
        case .workout: "Mai edzés,"
        case .potlas: "Pótlás,"
        case .done: "Megvolt,"
        case .rest: "Ma nincs edzés,"
        case .sport: "Sportnap,"
        case .none: "Szabad nap,"
        case .past: "Az a nap,"
        case .future: "Terv,"
        default: ""
        }
    }

    /// The object by kind: the dumbbell for the lifting day, the kettlebell for a make-up, the mat for rest …
    private func object(_ t: EdzesFulToday, _ m: EdzesFulModel) -> String {
        switch t.kind {
        case .workout: t.primary == .resume ? "stopwatch" : "dumbbell"
        case .potlas: "kettlebell"
        case .done: "medal"
        case .rest: "mat"
        case .sport: "sneakers"
        case .none: "clipboard"
        case .past: m.week.first(where: \.isSelected)?.gym == .done ? "medal" : "hourglass"
        case .future: "calendar"
        default: "dumbbell"
        }
    }

    @ViewBuilder private func heroFoot(_ t: EdzesFulToday, _ m: EdzesFulModel) -> some View {
        VStack(alignment: .leading, spacing: MT.s3) {
            if !t.facts.isEmpty {
                // one row when it fits; stacked when the text is large (the chips truncated to „17:30 kez…")
                let chips = ForEach(t.facts) { f in
                    // icon + value only; the word („kezdés”, „gyakorlat”) lives in VoiceOver
                    MTChip(text: f.label.hasPrefix("perc") ? "\(f.value) perc" : f.value, ink: .peach, symbol: f.icon)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(f.value) \(f.label)")
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: MT.s2) { chips }
                    VStack(alignment: .leading, spacing: MT.s2) { chips }
                }
            }
            if let p = t.progress {
                MTBar(label: "Edzés közben", value: "\(Int((p * 100).rounded())) % megvan", fraction: p, ink: .peach)
            }
            // the primary pill and the calendar icon share one row (the icon alone on its own row looked orphaned)
            HStack(spacing: MT.s3) {
                switch t.primary {
                case .start: MTPill(title: "Indítom", symbol: "play.fill", action: actions.start)
                case .resume: MTPill(title: "Folytatom", symbol: "play.fill", action: actions.start)
                case .result: MTPill(title: "Megnézem az eredményt", symbol: "chart.bar.fill", action: actions.result)
                case .none:
                    if m.mezo == nil && t.kind != .past && t.kind != .future {
                        MTPill(title: RutinFeature.enabled ? "Rutin építése" : "Mezociklus építése", action: actions.buildOrStart)
                    }
                }
                if t.canPickOtherDay {
                    MTIconPill(symbol: "calendar", label: "Másik nap", kind: .soft, action: actions.otherDay)
                }
            }
            if t.movement {
                MTPill(title: "Aznapi mozgás", kind: .soft, symbol: nil, action: actions.movement)
            }
            if t.canTakeToday {
                MTPill(title: "Mégis a mai napot csinálom", kind: .quiet, symbol: nil, action: actions.takeToday)
            }
        }
    }

    // MARK: - tiles

    private func tiles(_ m: EdzesFulModel) -> some View {
        MTTileRow(alignment: .center) {
            ForEach(m.loads) { l in
                MTMetricTile(label: l.title, value: l.status == .calibrating ? nil : "\(l.value)",
                             object: l.title == "Kardió" ? "rope" : "kettlebell", ink: loadInk(l)) {
                    if l.status == .calibrating {
                        MTChip(text: loadWord(l), ink: .neutral)
                    } else {
                        MTGauge(value: Double(l.value), scale: 0...Double(max(1, l.top)),
                                band: Double(l.low)...Double(max(l.low, l.high)), ink: loadInk(l),
                                a11y: l.accessibility, height: 6)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(l.accessibility)
            }
            MTMetricTile(label: "Sport", value: m.sport.planned == 0 && m.sport.done == 0 ? nil : "\(m.sport.done)/\(m.sport.planned)",
                         object: "sneakers", ink: .sky, action: actions.openSport) {
                sportSegments(m.sport)
            }
        }
    }

    /// Done / planned sessions as small segments: filled sky = done, track = still to come.
    @ViewBuilder private func sportSegments(_ s: EdzesFulSport) -> some View {
        let total = min(max(s.planned, s.done), 7)
        if total > 0 {
            HStack(spacing: 3) {
                ForEach(0..<total, id: \.self) { i in
                    Capsule().fill(i < s.done ? MTInk.sky.fill : MT.track).frame(height: 6)
                }
            }
            .frame(height: 14)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("A héten \(s.done) a(z) \(s.planned) sportból megvolt")
        }
    }

    private func loadInk(_ l: EdzesFulLoad) -> MTInk {
        switch l.status {
        case .calibrating: .neutral
        case .low: .sky
        case .optimal: .leaf
        case .high: .peach
        }
    }

    private func loadWord(_ l: EdzesFulLoad) -> String {
        switch l.status {
        case .calibrating: "Tanulom"
        case .low: "Alacsony"
        case .optimal: "Sávban"
        case .high: "Magas"
        }
    }

    // MARK: - the week

    private func weekBlock(_ m: EdzesFulModel) -> some View {
        VStack(alignment: .leading, spacing: MT.s4) {
            MTSectionHead(title: "A heted")
            MTColumns(columns: m.week.map { d in
                let mark = d.gym != .rest ? d.gym : d.sport
                return MTColumns.Column(id: d.date, label: d.letter, fraction: fraction(mark), on: d.isSelected,
                                        ink: ink(for: mark, sport: d.gym == .rest) ?? .neutral, spoken: d.accessibility)
            }, height: 78) { id in
                day.pick(key: id, allowsFuture: true)
            }
            HStack(spacing: MT.s2) {
                MTChip(text: "megvolt", ink: .leaf)
                MTChip(text: "tervezett", ink: .peach)
                MTChip(text: "kimaradt", ink: .berry)
                MTChip(text: "csak sport", ink: .sky)
            }
        }
        .padding(MT.s5).mtMilk()
    }

    private func fraction(_ mark: EdzesFulDay.Mark) -> Double? {
        switch mark {
        case .done: 1
        case .planned: 0.62
        case .missed: 0.3
        case .rest: nil
        }
    }

    // MARK: - mezociklus

    @ViewBuilder private func mezoBlock(_ m: EdzesFulModel) -> some View {
        if let z = m.mezo {
            VStack(alignment: .leading, spacing: MT.s4) {
                MTRow(object: "kettlebell", title: z.title,
                      line: [z.split, z.dateText].compactMap { $0 }.joined(separator: " · "), action: actions.openMezo) {
                    HStack(spacing: MT.s2) {
                        MTChip(text: "\(z.week). hét / \(z.weeks)", ink: .peach)
                        MTChevron()
                    }
                }
                MTColumns(columns: z.loads.enumerated().map { i, v in
                    MTColumns.Column(id: "w\(i)", label: "\(i + 1)", fraction: v, on: i + 1 == z.week, ink: .peach,
                                     spoken: "\(i + 1). hét" + (i < z.phases.count ? ", \(z.phases[i])" : ""))
                }, height: 70)
                if z.week >= 1, z.week <= z.phases.count {
                    Text("Most: \(z.phases[z.week - 1])").font(MT.caption).foregroundStyle(MT.ink3)
                }
            }
            .padding(MT.s5).mtMilk()
        } else {
            MTEmpty(object: "clipboard", title: "Nincs futó mezociklusod",
                    text: RutinFeature.enabled
                        ? "Az edzésblokk a Rutinnal indul: cél, edzés, étel és alvás egyben."
                        : "Építs egyet, vagy indíts egy meglévőt.",
                    actionTitle: RutinFeature.enabled ? "Rutin építése" : "Építés vagy indítás", action: actions.buildOrStart)
        }
    }

    // MARK: - load bars

    @ViewBuilder private func loadBlock(_ m: EdzesFulModel) -> some View {
        if !m.loads.isEmpty {
            MTFold(title: "Terhelés a héten") {
                VStack(alignment: .leading, spacing: MT.s4) {
                    ForEach(m.loads) { l in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(l.title).font(MT.label).foregroundStyle(MT.ink2)
                                Spacer(minLength: MT.s2)
                                Text(l.status == .calibrating ? "Tanulom" : "\(l.value)")
                                    .font(MT.display(15, .semibold, relativeTo: .subheadline))
                                    .foregroundStyle(l.status == .calibrating ? MT.ink3 : MT.ink).monospacedDigit()
                            }
                            MTGauge(value: l.status == .calibrating ? nil : Double(l.value), scale: 0...Double(max(1, l.top)),
                                    band: l.status == .calibrating ? nil : Double(l.low)...Double(max(l.low, l.high)),
                                    ink: loadInk(l),
                                    a11y: l.status == .calibrating
                                        ? "\(l.title): még tanulom, kell néhány hét adat"
                                        : "\(l.title) \(l.value), \(loadWord(l)), optimális sáv \(l.low) és \(l.high) között")
                        }
                    }
                }
            }
        }
    }

    // MARK: - muscles

    @ViewBuilder private func musclesBlock(_ m: EdzesFulModel) -> some View {
        VStack(alignment: .leading, spacing: MT.s4) {
            MTSectionHead(title: "Izmok terhelése")
            if !m.muscles.isEmpty {
                // the legend, said once for every bar below
                HStack(spacing: MT.s2) {
                    MTChip(text: "terem", ink: .leaf)
                    MTChip(text: "sport", ink: .sky)
                }
            }
            if m.muscles.isEmpty {
                Text("Ezen a héten még nincs terhelés. Az első edzés vagy sport után itt látod, melyik izmod mennyire terhelt.")
                    .font(MT.body).foregroundStyle(MT.ink2).fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(m.muscles) { u in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(u.name).font(MT.label).foregroundStyle(MT.ink2)
                            Spacer(minLength: MT.s2)
                            Text("\(Int((u.level * 100).rounded())) %")
                                .font(MT.display(15, .semibold, relativeTo: .subheadline)).foregroundStyle(MT.ink).monospacedDigit()
                        }
                        // the bar's length = the load; inside it, gym (leaf) and sport (sky) share it
                        MTSplitBar(parts: [
                            .init(fraction: u.level * Double(u.gymShare) / 100, ink: .leaf),
                            .init(fraction: u.level * Double(u.sportShare) / 100, ink: .sky)
                        ], a11y: u.accessibility)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(u.accessibility)
                }
            }
        }
        .padding(MT.s5).mtMilk()
    }

    // MARK: - sport

    private func sportBlock(_ m: EdzesFulModel) -> some View {
        VStack(alignment: .leading, spacing: MT.s3) {
            MTSectionHead(title: "Sport a héten", more: "Részletek", onMore: actions.openSport)
            if m.sport.rows.isEmpty {
                Text("Ezen a héten nincs tervezett sport.").font(MT.body).foregroundStyle(MT.ink2)
            } else {
                ForEach(Array(m.sport.rows.enumerated()), id: \.element.id) { i, r in
                    if i > 0 { MTRule() }
                    MTRow(object: "sneakers", title: r.name,
                          line: [r.when, r.detail].compactMap { $0 }.joined(separator: " · ")) {
                        MTStateMark(state: r.done ? .done : .waiting, label: r.done ? "Megvolt" : "Tervezett")
                    }
                }
            }
            HStack { Spacer(); MTIconPill(symbol: "plus", label: "Sport rögzítése", kind: .soft, action: actions.logSport) }
        }
        .padding(MT.s5).mtMilk()
    }

    // MARK: - doors

    private func doors(_ m: EdzesFulModel) -> some View {
        VStack(alignment: .leading, spacing: MT.s1) {
            Text("Máshogy edzenél?").font(MT.head).foregroundStyle(MT.ink).accessibilityAddTraits(.isHeader)
                .padding(.bottom, MT.s2)
            MTRow(object: "stopwatch", title: "Egyedi edzés", action: actions.customWorkout)
            MTRule()
            MTRow(object: "sneakers", title: "Egyedi sport", action: actions.customSport)
            if m.today.canPickOtherDay {
                MTRule()
                MTRow(object: "calendar", title: "Másik nap edzése",
                      action: actions.otherDay)
            }
            if m.today.movement {
                MTRule()
                MTRow(object: "watch", title: "Aznapi mozgás", action: actions.movement)
            }
            MTRule()
            MTRow(object: "kettlebell", title: "Mezociklusok", action: actions.openMezo)
            MTRule()
            MTRow(object: "dumbbell", title: "Mi van a termemben", action: actions.openSettings)
        }
        .padding(MT.s5).mtMilk()
    }
}
