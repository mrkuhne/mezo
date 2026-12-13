import SwiftUI
import BoopCore
import BoopDesign

/// The two layers of training in the mist: the gym in the page's amber, sport in a cool blue.
enum ParaEdzes {
    static let gym = PRTone.edzes.accent
    static let sport = Color(red: 0.66, green: 0.80, blue: 1.0)
}

/// **Edzés in the mist** — what I train today, how, and where I stand.
///
/// Glance: today's workout as the one porcelain tile with its main button. Explore: the mezociklus beside the two
/// free entries, then the week (cardio and muscle load against your own band, the week's sport). Deep dive: load
/// per muscle group. A pure view over `EdzesFulModel` and `EdzesFulActions` — the Edzés room owns every flow.
struct ParaEdzesPage: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions
    let today: String
    let selected: String
    var onWeek: (Int) -> Void = { _ in }
    var onToday: () -> Void = {}

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var scrollTo: String?

    private var showsToday: Bool { model.mezo != nil || model.today.kind != .none }

    var body: some View {
        PRPage(tone: .edzes, title: "Edzés", day: Para.headerDay(selected, today: today), week: week,
               onPickDay: actions.pickDay, onWeek: onWeek, onCalendar: actions.calendar, onToday: onToday, scrollTo: $scrollTo,
               controls: { PRRoundButton("dumbbell", label: "Mi van a termemben", size: 38, action: actions.openSettings) }) {
            if model.today.kind == .loading {
                PRTile(.porcelain) {
                    VStack(alignment: .leading, spacing: 14) { PRSkeleton(width: 90, height: 12); PRSkeleton(width: 240, height: 30); PRSkeleton(width: 130); PRSkeleton(height: 48) }
                }
                .accessibilityElement(children: .ignore).accessibilityLabel("Töltöm a mai edzésedet")
            } else if showsToday {
                todayTile.prArrive(0)
            }
            if let mezo = model.mezo {
                bento(mezo).prArrive(1)
            } else {
                buildTile.prArrive(1)
                HStack(alignment: .top, spacing: PR.gap) { free(.gym); free(.sport) }
                    .fixedSize(horizontal: false, vertical: true).prArrive(2)
            }
            PRSectionTitle("A heted").id("loads")
            loads.prArrive(3)
            sportTile.prArrive(4)
            muscles.id("muscles")
            Color.clear.frame(height: 1).id("bottom")
        }
        #if DEBUG
        // Simulator review: `-edzesFulScroll loads|muscles|bottom`.
        .task {
            guard let to = UserDefaults.standard.string(forKey: "edzesFulScroll") else { return }
            try? await Task.sleep(for: .milliseconds(900))
            scrollTo = to
        }
        #endif
    }

    private var week: [VKWeekDay] {
        model.week.map { d in
            let mark: VKWeekDay.Mark = switch d.gym { case .done: .done; case .planned: .planned; case .missed: .missed; case .rest: .none }
            let dot: Color? = switch d.sport {
            case .done: ParaEdzes.sport
            case .planned: ParaEdzes.sport.opacity(0.5)
            case .missed: PR.worse.opacity(0.8)
            case .rest: nil
            }
            return VKWeekDay(date: d.date, letter: d.letter, number: d.number, isToday: d.isToday, isSelected: d.isSelected,
                             mark: mark, dot: dot, accessibility: d.accessibility)
        }
    }

    // ── glance: today ────────────────────────────────────────────────────────────────────────────────────

    private var todayTile: some View {
        let t = model.today
        return PRTile(.porcelain) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 8) {
                    Image(systemName: todayIcon).font(.system(size: 13, weight: .semibold)).prInk(2).accessibilityHidden(true)
                    Text(t.label.uppercased()).font(.prCaption).tracking(1.1).prInk(2)
                    if t.progress != nil {
                        Text("FUT").font(.pr(10.5, .semibold, relativeTo: .caption2)).tracking(1).foregroundStyle(.white)
                            .padding(.horizontal, 7).padding(.vertical, 2).background(Capsule().fill(PR.teal))
                    }
                    Spacer(minLength: 8)
                    if let badge = t.badge {
                        Text(badge).font(.prLabel).prInk(2).lineLimit(1)
                            .padding(.horizontal, 10).padding(.vertical, 5).background(Capsule().fill(PR.onPorcelain.opacity(0.07)))
                    } else if let age = model.ageText {
                        Text(age).font(.prLabel).prInk(3)
                    }
                }
                .accessibilityElement(children: .combine)
                VStack(alignment: .leading, spacing: 4) {
                    Text(t.title).font(.prTitle).prInk(1).fixedSize(horizontal: false, vertical: true)
                    if let sub = t.focus ?? t.line {
                        Text(sub).font(.prBody).prInk(2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                if !t.facts.isEmpty {
                    HStack(alignment: .top, spacing: 0) {
                        ForEach(Array(t.facts.enumerated()), id: \.element.id) { i, f in
                            if i > 0 { Rectangle().fill(PR.porcelainLine).frame(width: 1, height: 36).padding(.trailing, 14) }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(f.value).font(.pr(22, .regular, relativeTo: .title3)).monospacedDigit().prInk(1)
                                    .lineLimit(1).minimumScaleFactor(0.7)
                                Text(f.label).font(.prCaption).prInk(3).lineLimit(1).minimumScaleFactor(0.8)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                if let p = t.progress {
                    VStack(alignment: .leading, spacing: 6) {
                        PRTrack(value: p, hue: PR.teal)
                        Text("\(Int((p * 100).rounded())) % megvan").font(.prLabel).prInk(2)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(Int((p * 100).rounded())) százalék megvan")
                }
                todayActions(t)
            }
        }
    }

    @ViewBuilder private func todayActions(_ t: EdzesFulToday) -> some View {
        VStack(spacing: 4) {
            if t.primary != .none {
                let stack = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
                stack {
                    switch t.primary {
                    case .start: PRPill("Indítás", icon: "play.fill", wide: true, action: actions.start)
                    case .resume: PRPill("Folytatom", icon: "play.fill", wide: true, action: actions.start)
                    case .result: PRPill("Megnézem a mai eredményt", icon: "arrow.right", wide: true, action: actions.result)
                    case .none: EmptyView()
                    }
                    if t.canPickOtherDay {
                        PRPill("Másik nap", icon: "arrow.left.arrow.right", kind: .secondary, action: actions.otherDay)
                    }
                }
            }
            if t.movement && t.primary == .none {
                PRPill("Aznapi mozgás", icon: "figure.mixed.cardio", kind: .secondary, wide: true, action: actions.movement)
            }
            if t.movement && t.primary != .none { link("Aznapi mozgás", action: actions.movement) }
            if t.canPickOtherDay && t.primary == .none { link("Másik napot csinálok ma", action: actions.otherDay) }
            if t.canTakeToday { link("Mégis a mai napot csinálom", action: actions.takeToday) }
        }
    }

    private var todayIcon: String {
        switch model.today.kind {
        case .rest: "moon.zzz"
        case .sport: "figure.volleyball"
        case .done, .past: "checkmark"
        default: "dumbbell"
        }
    }

    private func link(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(text).font(.prLabel).prInk(2)
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).prInk(3)
            }
            .frame(maxWidth: .infinity, minHeight: PR.touch).contentShape(Rectangle())
        }
        .buttonStyle(PRPressStyle())
    }

    // ── explore: the mezociklus and the two free entries ─────────────────────────────────────────────────

    private func bento(_ mezo: EdzesFulMezo) -> some View {
        let stacked = typeSize >= .xxLarge
        let layout = stacked ? AnyLayout(VStackLayout(spacing: PR.gap)) : AnyLayout(HStackLayout(alignment: .top, spacing: PR.gap))
        return layout {
            mezoTile(mezo)
            VStack(spacing: PR.gap) { free(.gym); free(.sport) }
                .frame(maxWidth: stacked ? .infinity : 150)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func mezoTile(_ mezo: EdzesFulMezo) -> some View {
        PRTile(.glass, openLabel: "Mezociklus részletei", onOpen: actions.openMezo, stretch: true) {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Mezociklus").font(.prLabel).foregroundStyle(PR.ink3)
                    Text(mezo.title).font(.prHeadline).foregroundStyle(PR.ink).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.trailing, 44)
                PRValue("\(mezo.week)", unit: "/ \(mezo.weeks) hét", font: .prNumber)
                Text([mezo.split, mezo.dateText].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.prLabel).foregroundStyle(PR.ink2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                ParaWeekBars(mezo: mezo).frame(height: 72)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Mezociklus: \(mezo.title), \(mezo.week). hét a \(mezo.weeks)-ből. \(mezo.phases.indices.contains(mezo.week - 1) ? mezo.phases[mezo.week - 1] : "")")
        }
    }

    private enum Free { case gym, sport }

    private func free(_ which: Free) -> some View {
        let gym = which == .gym
        let title = gym ? "Egyedi edzés" : "Egyedi sport"
        let line = gym ? "Egy saját edzésed, a blokkon kívül." : "Futás, röplabda, bármi, amit mozogtál."
        let act = gym ? actions.customWorkout : actions.customSport
        return Button(action: act) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: gym ? "dumbbell" : "figure.run").font(.system(size: 17, weight: .regular))
                        .foregroundStyle(gym ? ParaEdzes.gym : ParaEdzes.sport).accessibilityHidden(true)
                    Spacer(minLength: 4)
                    Image(systemName: "plus").font(.system(size: 13, weight: .semibold)).foregroundStyle(PR.ink2)
                        .frame(width: 30, height: 30).background(Circle().fill(.white.opacity(0.16)))
                }
                Spacer(minLength: 0)
                Text(title).font(.prHeadline).foregroundStyle(PR.ink).fixedSize(horizontal: false, vertical: true)
                Text(line).font(.prCaption).foregroundStyle(PR.ink3).fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background { PRSurface(.glass, shape: PRTileShape(radius: PR.radiusSmall + 4)) }
            .contentShape(PRTileShape(radius: PR.radiusSmall + 4))
        }
        .buttonStyle(PRPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title).accessibilityHint(line).accessibilityAddTraits(.isButton)
    }

    private var buildTile: some View {
        PRTile(showsToday ? .glass : .porcelain) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("MEZOCIKLUS").font(.prCaption).tracking(1.1).prInk(3)
                    Text(RutinFeature.enabled ? "Építsd fel a Rutinod" : "Mezociklus építése / indítása").font(.prTitle).prInk(1)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(RutinFeature.enabled ? "Most nincs futó mezociklusod. Az edzésblokk a Rutinnal indul: cél, edzés, étel és alvás egyben."
                     : "Most nincs futó mezociklusod. Építs újat az évad edzésnapjaira, vagy indíts el egyet a sablonjaid közül.")
                    .font(.prBody).prInk(2).fixedSize(horizontal: false, vertical: true)
                PRPill(RutinFeature.enabled ? "Rutin építése" : "Építés vagy indítás", icon: "plus", wide: true, action: actions.buildOrStart)
            }
        }
    }

    // ── the week: load against your own band, and sport ──────────────────────────────────────────────────

    @ViewBuilder private var loads: some View {
        if !model.loads.isEmpty {
            let stacked = typeSize >= .xxLarge
            let layout = stacked ? AnyLayout(VStackLayout(spacing: PR.gap)) : AnyLayout(HStackLayout(alignment: .top, spacing: PR.gap))
            layout { ForEach(model.loads) { loadTile($0) } }
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func loadStatus(_ l: EdzesFulLoad) -> (String, Color) {
        switch l.status {
        case .calibrating: ("Tanulom", PR.ink3)
        case .low: ("Alacsony", PR.ink2)
        case .optimal: ("Optimális", PR.better)
        case .high: ("Magas", PR.worse)
        }
    }

    private func loadTile(_ l: EdzesFulLoad) -> some View {
        let (word, color) = loadStatus(l)
        return PRTile(.glass, stretch: true) {
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(l.title + " terhelés").font(.prLabel).foregroundStyle(PR.ink3)
                    Text(word).font(.prHeadline).foregroundStyle(color)
                }
                ParaLoadGauge(value: Double(l.value), top: Double(max(1, l.top)),
                              band: l.status == .calibrating ? nil : Double(l.low)...Double(l.high))
                    .frame(height: 92)
                    .overlay(alignment: .bottom) { PRValue("\(l.value)", font: .prNumberSmall) }
                Spacer(minLength: 0)
                Text(l.status == .calibrating ? "Még tanulom, kell néhány hét adat" : "Optimális sáv: \(l.low)–\(l.high)")
                    .font(.prCaption).foregroundStyle(PR.ink3).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(l.accessibility)
    }

    private var sportTile: some View {
        let s = model.sport
        return PRTile(.glass, openLabel: "Sport részletei", onOpen: actions.openSport) {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Sport a héten").font(.prHeadline).foregroundStyle(PR.ink).padding(.trailing, 44)
                    PRValue("\(s.done)", unit: s.planned > 0 ? "/ \(s.planned) alkalom" : "alkalom")
                }
                .accessibilityElement(children: .combine)
                if s.rows.isEmpty {
                    Text("Ezen a héten nincs tervezett sport.").font(.prBody).foregroundStyle(PR.ink2)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(s.rows.prefix(3).enumerated()), id: \.element.id) { i, r in
                            if i > 0 { PRDivider() }
                            HStack(spacing: 10) {
                                Image(systemName: r.done ? "checkmark.circle.fill" : "circle").font(.system(size: 15))
                                    .foregroundStyle(r.done ? PR.better : PR.ink3).accessibilityHidden(true)
                                Text(r.name).font(.prBody).foregroundStyle(PR.ink)
                                Spacer(minLength: 8)
                                Text(r.when).font(.prLabel).foregroundStyle(PR.ink2)
                            }
                            .padding(.vertical, 10)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(r.name), \(r.when), \(r.done ? "megvolt" : "tervezett")")
                        }
                    }
                }
                PRPill("Rögzítés", icon: "plus", kind: .secondary, wide: true, action: actions.logSport)
                    .accessibilityLabel("Sport rögzítése")
            }
        }
    }

    // ── deep dive: load per muscle group ─────────────────────────────────────────────────────────────────

    private var muscles: some View {
        PRTile(.glass) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Izmok terhelése").font(.prHeadline).foregroundStyle(PR.ink).accessibilityAddTraits(.isHeader)
                    Spacer()
                    HStack(spacing: 10) { legend("terem", ParaEdzes.gym); legend("sport", ParaEdzes.sport) }
                }
                if model.muscles.isEmpty {
                    Text("Ezen a héten még nincs terhelés. Az első edzés vagy sport után itt látod, melyik izmod mennyire terhelt.")
                        .font(.prBody).foregroundStyle(PR.ink2).fixedSize(horizontal: false, vertical: true)
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .leading),
                                             count: typeSize.isAccessibilitySize ? 1 : 2), alignment: .leading, spacing: 20) {
                        ForEach(model.muscles) { muscle($0) }
                    }
                }
            }
        }
    }

    private func legend(_ t: String, _ c: Color) -> some View {
        HStack(spacing: 4) { Circle().fill(c).frame(width: 7, height: 7); Text(t).font(.prCaption).foregroundStyle(PR.ink3) }
    }

    private func muscle(_ m: EdzesFulMuscle) -> some View {
        let total = max(1, m.gymShare + m.sportShare)
        let gymPart = Double(m.gymShare) / Double(total)
        return HStack(alignment: .center, spacing: 10) {
            VKMuscleMark(muscles: m.tokens, level: 1, first: ParaEdzes.gym, second: ParaEdzes.sport, firstShare: gymPart, crop: true)
                .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 4) {
                Text(m.name).font(.prBody).foregroundStyle(PR.ink).lineLimit(1).minimumScaleFactor(0.8)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(Int((min(m.level, 1) * 100).rounded())) %").font(.prLabel).monospacedDigit().foregroundStyle(PR.ink2)
                    Text("terhelés").font(.prLabel).foregroundStyle(PR.ink3)
                }
                .lineLimit(1).minimumScaleFactor(0.8)
                ParaSegments(used: m.level, gymPart: gymPart)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(m.accessibility)
    }
}

/// The mezociklus as thin bars: weeks behind you solid, the current one lit, a deload week dashed.
private struct ParaWeekBars: View {
    let mezo: EdzesFulMezo
    var body: some View {
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(Array(mezo.loads.enumerated()), id: \.offset) { i, load in
                let n = i + 1
                let deload = mezo.phases.indices.contains(i) && mezo.phases[i] == "Pihenőhét"
                VStack(spacing: 5) {
                    GeometryReader { g in
                        VStack(spacing: 0) {
                            Spacer(minLength: 0)
                            bar(n: n, deload: deload).frame(height: max(8, g.size.height * load))
                        }
                    }
                    Text(n == mezo.week ? (mezo.phases.indices.contains(i) ? mezo.phases[i] : "\(n).") : "\(n).")
                        .font(.pr(10.5, n == mezo.week ? .semibold : .regular, relativeTo: .caption2))
                        .foregroundStyle(n == mezo.week ? PR.ink : PR.ink3).lineLimit(1).fixedSize()
                }
                .frame(maxWidth: .infinity)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func bar(n: Int, deload: Bool) -> some View {
        let shape = Capsule()
        if n == mezo.week { shape.fill(.white) }
        else if deload { shape.strokeBorder(.white.opacity(0.4), style: StrokeStyle(lineWidth: 1.2, dash: [3, 3])) }
        else if n < mezo.week { shape.fill(ParaEdzes.gym.opacity(0.75)) }
        else { shape.fill(.white.opacity(0.18)) }
    }
}

/// Ten pills: the used-up part lit — gym amber first, then sport blue — the rested part dim.
private struct ParaSegments: View {
    let used: Double
    let gymPart: Double
    var body: some View {
        let lit = Int((max(0, min(1, used)) * 10).rounded())
        let gym = Int((Double(lit) * gymPart).rounded())
        HStack(spacing: 3) {
            ForEach(0..<10, id: \.self) { i in
                Capsule().fill(i < gym ? ParaEdzes.gym : i < lit ? ParaEdzes.sport : .white.opacity(0.16)).frame(height: 6)
            }
        }
        .frame(maxWidth: 130)
    }
}

/// A small half-dial: a value on its scale, your own band as a thicker faint arc, the value as a dot.
struct ParaLoadGauge: View {
    let value: Double
    let top: Double
    let band: ClosedRange<Double>?
    var hue: Color = .white
    /// Nothing measured: only the empty scale.
    var empty = false
    /// Past the top of the scale (Terhelés over 100 %): a bright bar at the arc's end, as the old dial drew.
    var over = false
    @State private var shown: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduce

    private var target: Double { empty ? 0 : min(max(value / max(top, 1), 0), 1) }

    var body: some View {
        ParaLoadGaugeFace(t: shown, band: band.map { ($0.lowerBound / max(top, 1))...min($0.upperBound / max(top, 1), 1) }, hue: hue, empty: empty, over: over)
            .onAppear { withAnimation(reduce ? nil : PRMotion.settle.delay(0.15)) { shown = target } }
            .onChange(of: target) { _, v in withAnimation(reduce ? PRMotion.still : PRMotion.settle) { shown = v } }
            .accessibilityHidden(true)
    }
}

private struct ParaLoadGaugeFace: View, @preconcurrency Animatable {
    var t: Double
    let band: ClosedRange<Double>?
    let hue: Color
    let empty: Bool
    var over = false
    var animatableData: Double { get { t } set { t = newValue } }

    var body: some View {
        Canvas { ctx, size in
            let r = min(size.width / 2 - 8, size.height - 10)
            let c = CGPoint(x: size.width / 2, y: size.height - 4)
            func arc(_ a: Double, _ b: Double) -> Path {
                Path { p in p.addArc(center: c, radius: r, startAngle: .degrees(180 + 180 * a), endAngle: .degrees(180 + 180 * b), clockwise: false) }
            }
            ctx.stroke(arc(0, 1), with: .color(.white.opacity(0.22)), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: empty ? [2, 5] : []))
            if let band {
                ctx.stroke(arc(band.lowerBound, band.upperBound), with: .color(.white.opacity(0.30)), style: StrokeStyle(lineWidth: 9, lineCap: .round))
            }
            guard !empty else { return }
            ctx.stroke(arc(0, max(t, 0.001)), with: .color(hue), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            if over { ctx.stroke(arc(0.93, 1), with: .color(.white), style: StrokeStyle(lineWidth: 7, lineCap: .round)) }
            let ang = Angle.degrees(180 + 180 * t).radians
            let pt = CGPoint(x: c.x + r * cos(ang), y: c.y + r * sin(ang))
            ctx.fill(Path(ellipseIn: CGRect(x: pt.x - 6.5, y: pt.y - 6.5, width: 13, height: 13)), with: .color(.white))
            ctx.fill(Path(ellipseIn: CGRect(x: pt.x - 3, y: pt.y - 3, width: 6, height: 6)), with: .color(hue == .white ? Color(white: 0.2) : hue))
        }
    }
}
