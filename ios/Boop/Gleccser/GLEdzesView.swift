import SwiftUI
import BoopCore
import BoopDesign

/// **Edzés** in the Gleccser look (mezo-r36n9.430): what do I train, how do I perform and progress. A drop-in face
/// for `EdzesRoom`: the same `EdzesFulModel` and the same fifteen `EdzesFulActions`, so the player, briefing,
/// ceremony, mezociklus, builder, year plan and every sheet stay the room's. Glance: today's session with its one
/// action. Explore: the block, free training, the week's load and sport, the muscles. Deep: the room's pages.
struct GLEdzesView: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions
    var onToday: () -> Void = {}
    @Environment(\.openAccount) private var openAccount
    @Environment(\.dynamicTypeSize) private var typeSize

    private var selectedIsToday: Bool { model.week.first(where: \.isSelected)?.isToday ?? true }
    private var selectedDate: String { model.week.first(where: \.isSelected)?.date ?? GLDay.today() }

    var body: some View {
        GLScaffold(page: "Edzés", tint: .edzes, onCalendar: actions.calendar, onSettings: { openAccount() },
                   backToToday: selectedIsToday ? nil : onToday) {
            GLCore(days: coreDays, tint: .edzes, onPick: actions.pickDay,
                   onWeek: { actions.pickDay(GLDates.swipe(from: selectedDate, by: $0, lockFuture: false)) })
            today.id("glance")
            block.glReveal(0).id("blokk")
            free.glReveal(1)
            week.glReveal(2).id("loads")
            muscles.glReveal(3).id("muscles")
        }
    }

    // MARK: - The week core: the gym lane as the band, sport as the bead

    private var coreDays: [GLCoreDay] {
        let byDay = Dictionary(model.week.map { ($0.date, $0) }, uniquingKeysWith: { a, _ in a })
        if model.week.isEmpty { return GLDates.week(selected: selectedDate, lockFuture: false) }
        return model.week.map { d in
            let level: Double? = switch d.gym { case .done: 1; case .planned: 0.28; case .missed, .rest: nil }
            return GLCoreDay(id: d.date, letter: d.letter, number: d.number, isToday: d.isToday, isSelected: d.isSelected,
                             level: level, dot: byDay[d.date].map { $0.sport == .done || $0.sport == .planned } ?? false,
                             missed: d.gym == .missed || d.sport == .missed, accessibility: d.accessibility)
        }
    }

    // MARK: - Glance: today's session

    @ViewBuilder private var today: some View {
        let t = model.today
        if t.kind == .loading {
            VStack(alignment: .leading, spacing: GL.s4) {
                GLGlance("Töltöm a mai edzésedet", object: .kettlebell, tint: .edzes)
                GLPane { VStack(alignment: .leading, spacing: 12) { GLBone(width: 140); GLBone(); GLBone(width: 210) } }
                    .glGlint().accessibilityHidden(true)
            }
        } else {
            VStack(alignment: .leading, spacing: GL.s4) {
                HStack(alignment: .center, spacing: GL.s3) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Text(t.label).glLabel(t.kind == .unreachable ? GL.amberText : GL.ink3)
                            if t.progress != nil { GLStatus("Fut", kind: .watch) }
                            if let badge = t.badge { GLStatus(badge) }
                        }
                        Text(t.title).font(GLType.page).foregroundStyle(GL.ink)
                            .lineLimit(3).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
                        if let line = t.focus ?? t.line {
                            Text(line).font(GLType.callout).foregroundStyle(GL.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    if !typeSize.isAccessibilitySize {
                        GLObject(.kettlebell, tint: .edzes, size: 100).padding(.trailing, -8)
                    }
                }
                if !t.facts.isEmpty {
                    // the facts as icon cells on one grid: a clock for the start, a timer for the length…
                    HStack(alignment: .firstTextBaseline, spacing: GL.s4) {
                        ForEach(t.facts) { f in GLIconValue(f.icon, f.value, label: f.label, tint: GLTint.edzes.strong, big: true) }
                        Spacer(minLength: 0)
                    }
                }
                if let p = t.progress {
                    GLLevel(p, tint: .edzes, height: 8, aim: .reach)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(Int((p * 100).rounded())) százalék megvan")
                }
                actionsRow(t)
            }
        }
    }

    /// The card's actions as one row of round icon buttons: play = start, medal = the result, calendar = another
    /// day, the return arrow = back to today's plan, the figure = the day's movement. The main one is filled.
    @ViewBuilder private func actionsRow(_ t: EdzesFulToday) -> some View {
        HStack(spacing: GL.s3) {
            switch t.primary {
            case .start: primaryRound("play.fill", "Indítás", action: actions.start)
            case .resume: primaryRound("play.fill", "Folytatom", action: actions.start)
            case .result: GLIconButton("medal.fill", label: "Megnézem a mai eredményt", size: 52, action: actions.result)
            case .none: EmptyView()
            }
            if t.canPickOtherDay {
                GLIconButton("calendar", label: t.primary == .none ? "Másik napot csinálok ma" : "Másik nap", action: actions.otherDay)
            }
            if t.canTakeToday { GLIconButton("arrow.uturn.backward", label: "Mégis a mai napot csinálom", action: actions.takeToday) }
            if t.movement { GLIconButton("figure.mixed.cardio", label: "Aznapi mozgás", action: actions.movement) }
            Spacer(minLength: 0)
        }
    }

    private func primaryRound(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 20, weight: .bold)).foregroundStyle(GL.onFill)
                .frame(width: 60, height: 60)
                .background(Circle().fill(LinearGradient(colors: [GL.fillA, GL.fillB], startPoint: .topLeading, endPoint: .bottomTrailing)))
                .shadow(color: GL.fillA.opacity(0.35), radius: 10, y: 4)
                .contentShape(.circle)
        }
        .buttonStyle(GLPressStyle())
        .accessibilityLabel(label)
    }

    // MARK: - The block (mezociklus) or the way to build one

    @ViewBuilder private var block: some View {
        if let m = model.mezo {
            Button(action: actions.openMezo) {
                VStack(alignment: .leading, spacing: GL.s4) {
                    Text(m.title).font(GLType.title).foregroundStyle(GL.ink).multilineTextAlignment(.leading)
                    GLBars(m.loads.map { Optional($0) }, picked: max(0, m.week - 1), tint: .edzes)
                        .frame(height: 64)
                    // one slice per week of the block, this week outlined
                    GLSlices(count: m.weeks, filled: m.week, current: m.week - 1, tint: .edzes, height: 7)
                }
                .padding(18).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
            }
            .buttonStyle(GLPressStyle())
            .glFrost()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Mezociklus: \(m.title), \(m.week). hét a \(m.weeks)-ből\(m.phases.indices.contains(m.week - 1) ? ", most \(m.phases[m.week - 1])" : "")")
            .accessibilityHint("Megnyitja a mezociklusokat")
            .accessibilityAddTraits(.isButton)
        } else {
            GLPane {
                HStack(spacing: GL.s3) {
                    Text(RutinFeature.enabled ? "Építsd fel a Rutinod" : "Mezociklus építése / indítása")
                        .font(GLType.title).foregroundStyle(GL.ink)
                    Spacer(minLength: 8)
                    GLIconButton("plus", label: RutinFeature.enabled ? "Rutin építése" : "Építés vagy indítás", action: actions.buildOrStart)
                        .accessibilityHint("Most nincs futó mezociklusod")
                }
            }
        }
    }

    // MARK: - Free training: a workout of my own, any sport, the gym's kit

    private var free: some View {
        VStack(alignment: .leading, spacing: GL.s3) {
            let workout = freeTile("figure.strengthtraining.traditional", "Egyedi edzés", "Egy saját edzésed, a blokkon kívül.",
                                   action: actions.customWorkout)
            let sport = freeTile("figure.run", "Egyedi sport", "Futás, röplabda, bármi, amit mozogtál.",
                                 action: actions.customSport)
            if typeSize.isAccessibilitySize { VStack(spacing: GL.s3) { workout; sport } }
            else { HStack(alignment: .top, spacing: GL.s3) { workout; sport }.fixedSize(horizontal: false, vertical: true) }
            Button(action: actions.openSettings) {
                GLRow("slider.horizontal.3", title: "Mi van a termemben", tint: GLTint.edzes.strong)
                    .padding(.horizontal, 16).padding(.vertical, 4)
            }
            .buttonStyle(GLPressStyle())
            .glFrost()
            .accessibilityHint("Eszközök, amikkel az edzéseid számolnak")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Szabadon")
    }

    private func freeTile(_ symbol: String, _ title: String, _ line: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: GL.s3) {
                GLBead(symbol, tint: GLTint.edzes.strong, size: 36)
                Text(title).font(GLType.strong).foregroundStyle(GL.ink).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).contentShape(.rect)
        }
        .buttonStyle(GLPressStyle())
        .glFrost()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityHint(line)
        .accessibilityAddTraits(.isButton)
    }

    // MARK: - The week: cardio and muscle load as lenses, sport sessions

    private var week: some View {
        VStack(alignment: .leading, spacing: GL.s3) {
            if !model.loads.isEmpty {
                GLPane {
                    HStack(alignment: .top, spacing: GL.s3) {
                        ForEach(model.loads) { l in load(l).frame(maxWidth: .infinity) }
                    }
                }
            }
            sport
        }
    }

    private func load(_ l: EdzesFulLoad) -> some View {
        let top = Double(max(l.top, 1))
        let aim: GLAim = l.status == .calibrating ? .none : .band((Double(l.low) / top)...(Double(max(l.high, l.low)) / top))
        return VStack(spacing: 8) {
            Text(l.title).glLabel()
            GLLens(value: Double(l.value) / top, text: "\(l.value)", tint: .edzes, size: typeSize.isAccessibilitySize ? 96 : 112,
                   over: l.value > l.top, aim: aim)
            if l.status == .calibrating { Text("tanulom").font(GLType.caption).foregroundStyle(GL.ink3) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(l.accessibility)
    }

    private var sport: some View {
        let s = model.sport
        return GLPane {
            VStack(alignment: .leading, spacing: GL.s3) {
                HStack(spacing: GL.s3) {
                    Button(action: actions.openSport) {
                        HStack(spacing: 10) {
                            GLBead("figure.run", tint: GLTint.edzes.strong, size: 34)
                            if s.planned > 0 {
                                GLSlices(count: s.planned, filled: s.done, tint: GLTint(strong: GL.done, soft: GL.done.opacity(0.5)), height: 8)
                            } else {
                                Text("\(s.done)").font(GLType.numberM).monospacedDigit().foregroundStyle(GL.ink)
                            }
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(GLPressStyle())
                    .accessibilityLabel("Sport a héten: \(s.done)\(s.planned > 0 ? " a \(s.planned) alkalomból" : " alkalom")")
                    .accessibilityHint("Megnyitja a sport részleteit")
                    GLIconButton("plus", label: "Sport rögzítése", action: actions.logSport)
                }
                if s.rows.isEmpty {
                    Text("Nincs tervezett sport").font(GLType.callout).foregroundStyle(GL.ink3)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(s.rows.prefix(3).enumerated()), id: \.element.id) { i, r in
                            if i > 0 { GLDivider(inset: 0) }
                            HStack(spacing: 10) {
                                Image(systemName: r.done ? "checkmark.circle.fill" : "circle.dashed")
                                    .foregroundStyle(r.done ? GL.done : GL.ink3).accessibilityHidden(true)
                                Text(r.name).font(GLType.strong).foregroundStyle(GL.ink)
                                Spacer(minLength: 8)
                                Text(r.when).font(GLType.caption).foregroundStyle(GL.ink2)
                            }
                            .frame(minHeight: 40)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Muscles: how loaded each group is this week, gym and sport parts

    private var muscles: some View {
        VStack(alignment: .leading, spacing: GL.s3) {
            HStack(spacing: 10) {
                GLSection("Izmok terhelése")
                Spacer(minLength: 0)
                legend(GLTint.edzes.strong, "dumbbell.fill", "terem")
                legend(GLTint.test.strong, "figure.run", "sport")
            }
            GLPane {
                if model.muscles.isEmpty {
                    Text("Még nincs terhelés ezen a héten").font(GLType.callout).foregroundStyle(GL.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    let columns = typeSize.isAccessibilitySize ? [GridItem(.flexible())]
                        : [GridItem(.flexible(), spacing: GL.s5), GridItem(.flexible(), spacing: GL.s5)]
                    LazyVGrid(columns: columns, alignment: .leading, spacing: GL.s4) {
                        ForEach(model.muscles) { muscle($0) }
                    }
                }
            }
        }
    }

    private func legend(_ c: Color, _ symbol: String, _ word: String) -> some View {
        Image(systemName: symbol).font(.system(size: 12, weight: .semibold)).foregroundStyle(c)
            .frame(width: 26, height: 22)
            .background(Capsule().fill(c.opacity(0.14)))
            .accessibilityLabel(word)
    }

    private func muscle(_ m: EdzesFulMuscle) -> some View {
        let total = Double(max(1, m.gymShare + m.sportShare))
        let used = min(max(m.level, 0), 1)
        let gym = used * Double(m.gymShare) / total
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(m.name).font(GLType.strong).foregroundStyle(GL.ink).lineLimit(1).minimumScaleFactor(0.8)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(GL.track)
                    Capsule().fill(GLTint.test.strong).frame(width: geo.size.width * used)
                    Capsule().fill(GLTint.edzes.strong).frame(width: geo.size.width * gym)
                }
            }
            .frame(height: 7)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(m.accessibility)
    }
}
