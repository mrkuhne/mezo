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
                    HStack(alignment: .top, spacing: GL.s3) {
                        ForEach(t.facts) { f in
                            GLStat(f.label, value: f.value)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(16).glFrost(radius: GL.rTile, level: .low, shadow: false)
                }
                if let p = t.progress {
                    VStack(alignment: .leading, spacing: 6) {
                        GLLevel(p, tint: .edzes, height: 8)
                        Text("\(Int((p * 100).rounded())) % megvan").font(GLType.caption).foregroundStyle(GL.ink2)
                    }
                    .accessibilityElement(children: .combine)
                }
                actionsRow(t)
            }
        }
    }

    @ViewBuilder private func actionsRow(_ t: EdzesFulToday) -> some View {
        VStack(alignment: .leading, spacing: GL.s2) {
            switch t.primary {
            case .start: GLButton("Indítás", symbol: "play.fill", wide: true, action: actions.start)
            case .resume: GLButton("Folytatom", symbol: "play.fill", wide: true, action: actions.start)
            case .result: GLButton("Megnézem a mai eredményt", symbol: "medal.fill", style: .frost, wide: true, action: actions.result)
            case .none: EmptyView()
            }
            if t.canPickOtherDay {
                GLButton(t.primary == .none ? "Másik napot csinálok ma" : "Másik nap", symbol: "arrow.left.arrow.right",
                         style: .quiet, action: actions.otherDay)
            }
            if t.canTakeToday { GLButton("Mégis a mai napot csinálom", style: .quiet, action: actions.takeToday) }
            if t.movement { GLButton("Aznapi mozgás", symbol: "figure.mixed.cardio", style: .quiet, action: actions.movement) }
        }
    }

    // MARK: - The block (mezociklus) or the way to build one

    @ViewBuilder private var block: some View {
        if let m = model.mezo {
            Button(action: actions.openMezo) {
                VStack(alignment: .leading, spacing: GL.s4) {
                    HStack(spacing: 8) {
                        Text("Mezociklus").glLabel()
                        Spacer(minLength: 8)
                        Text("\(m.week). hét / \(m.weeks)").font(GLType.caption).monospacedDigit().foregroundStyle(GL.ink2)
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(GL.ink3)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(m.title).font(GLType.title).foregroundStyle(GL.ink).multilineTextAlignment(.leading)
                        Text([m.split, m.dateText].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(GLType.caption).foregroundStyle(GL.ink3)
                    }
                    GLBars(m.loads.map { Optional($0) }, picked: max(0, m.week - 1), tint: .edzes)
                        .frame(height: 72)
                    if m.phases.indices.contains(m.week - 1) {
                        Text("Most: \(m.phases[m.week - 1])").font(GLType.caption).foregroundStyle(GLTint.edzes.strong)
                    }
                }
                .padding(18).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
            }
            .buttonStyle(GLPressStyle())
            .glFrost()
            .accessibilityElement(children: .combine)
            .accessibilityHint("Megnyitja a mezociklusokat")
        } else {
            GLPane {
                VStack(alignment: .leading, spacing: GL.s3) {
                    Text("Mezociklus").glLabel()
                    Text(RutinFeature.enabled ? "Építsd fel a Rutinod" : "Mezociklus építése / indítása")
                        .font(GLType.title).foregroundStyle(GL.ink)
                    Text(RutinFeature.enabled ? "Most nincs futó mezociklusod. Az edzésblokk a Rutinnal indul: cél, edzés, étel és alvás egyben."
                         : "Most nincs futó mezociklusod. Építs újat az évad edzésnapjaira, vagy indíts el egyet a sablonjaid közül.")
                        .font(GLType.callout).foregroundStyle(GL.ink2).fixedSize(horizontal: false, vertical: true)
                    GLButton(RutinFeature.enabled ? "Rutin építése" : "Építés vagy indítás", symbol: "plus", action: actions.buildOrStart)
                }
            }
        }
    }

    // MARK: - Free training: a workout of my own, any sport, the gym's kit

    private var free: some View {
        VStack(alignment: .leading, spacing: GL.s3) {
            GLSection("Szabadon")
            let workout = freeTile("figure.strengthtraining.traditional", "Egyedi edzés", "Egy saját edzésed, a blokkon kívül.",
                                   "Választok", action: actions.customWorkout)
            let sport = freeTile("figure.run", "Egyedi sport", "Futás, röplabda, bármi, amit mozogtál.", "Rögzítem",
                                 action: actions.customSport)
            if typeSize.isAccessibilitySize { VStack(spacing: GL.s3) { workout; sport } }
            else { HStack(alignment: .top, spacing: GL.s3) { workout; sport }.fixedSize(horizontal: false, vertical: true) }
            Button(action: actions.openSettings) {
                GLRow("slider.horizontal.3", title: "Mi van a termemben", note: "Eszközök, amikkel az edzéseid számolnak",
                      tint: GLTint.edzes.strong, arrow: true)
                    .padding(.horizontal, 16).padding(.vertical, 4)
            }
            .buttonStyle(GLPressStyle())
            .glFrost()
        }
    }

    private func freeTile(_ symbol: String, _ title: String, _ line: String, _ cta: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: GL.s3) {
                GLBead(symbol, tint: GLTint.edzes.strong, size: 36)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(GLType.strong).foregroundStyle(GL.ink)
                    Text(line).font(GLType.caption).foregroundStyle(GL.ink3).fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                HStack(spacing: 4) {
                    Text(cta).font(GLType.caption)
                    Image(systemName: "arrow.right").font(.caption2.weight(.bold))
                }
                .foregroundStyle(GL.azure)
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
            GLSection("A heted")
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
        let (word, kind): (String, GLStatus.Kind) = switch l.status {
        case .calibrating: ("Tanulom", .neutral)
        case .low: ("Alacsony", .watch)
        case .optimal: ("Optimális", .good)
        case .high: ("Magas", .bad)
        }
        return VStack(spacing: 10) {
            Text("\(l.title) terhelés").glLabel()
            GLLens(value: Double(l.value) / top, text: "\(l.value)", tint: .edzes, size: typeSize.isAccessibilitySize ? 96 : 112,
                   band: l.status == .calibrating ? nil : (Double(l.low) / top)...(Double(max(l.high, l.low)) / top),
                   over: l.value > l.top)
            GLStatus(word, kind: kind)
            Text(l.status == .calibrating ? "Még tanulom, kell néhány hét adat" : "Optimális sáv: \(l.low)–\(l.high)")
                .font(GLType.text(12, .medium, relativeTo: .caption)).foregroundStyle(GL.ink3)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(l.accessibility)
    }

    private var sport: some View {
        let s = model.sport
        return GLPane {
            VStack(alignment: .leading, spacing: GL.s3) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("Sport a héten").font(GLType.title).foregroundStyle(GL.ink)
                    Spacer(minLength: 8)
                    Text("\(s.done)").font(GLType.numberL).monospacedDigit().foregroundStyle(GL.ink)
                    Text(s.planned > 0 ? "/ \(s.planned) alkalom" : "alkalom").font(GLType.caption).foregroundStyle(GL.ink2)
                }
                .accessibilityElement(children: .combine)
                if s.rows.isEmpty {
                    Text("Ezen a héten nincs tervezett sport.").font(GLType.callout).foregroundStyle(GL.ink2)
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
                HStack(spacing: GL.s2) {
                    GLButton("Részletek", style: .frost, action: actions.openSport)
                    GLButton("Rögzítés", symbol: "plus", style: .quiet, action: actions.logSport)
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
                legend(GLTint.edzes.strong, "terem")
                legend(GLTint.test.strong, "sport")
            }
            GLPane {
                if model.muscles.isEmpty {
                    Text("Ezen a héten még nincs terhelés. Az első edzés vagy sport után itt látod, melyik izmod mennyire terhelt.")
                        .font(GLType.callout).foregroundStyle(GL.ink2).fixedSize(horizontal: false, vertical: true)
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

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(c).frame(width: 7, height: 7)
            Text(t).font(GLType.text(12, .medium, relativeTo: .caption)).foregroundStyle(GL.ink3)
        }
        .accessibilityHidden(true)
    }

    private func muscle(_ m: EdzesFulMuscle) -> some View {
        let total = Double(max(1, m.gymShare + m.sportShare))
        let used = min(max(m.level, 0), 1)
        let gym = used * Double(m.gymShare) / total
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(m.name).font(GLType.strong).foregroundStyle(GL.ink).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                Text("\(Int((used * 100).rounded())) %").font(GLType.caption).monospacedDigit().foregroundStyle(GL.ink2)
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
