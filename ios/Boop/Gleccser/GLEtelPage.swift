import SwiftUI
import BoopCore
import BoopDesign

/// **Étel** as a main page in the Gleccser look (mezo-r36n9.430): how do I eat, and how does it fit my day. The
/// same model, routes and actions as `KajaPage` — the composition is new. Glance: the day's sentence, the score
/// lens and the energy against its target. Explore: the search door, the macros, quality and glucose, the energy
/// balance, the goals, the week's menu and list, the factors, the day's hours. Deep: every tap opens the page it
/// opened before (score, goals, a factor, a meal, search, menu, list).
struct GLEtelPage: View {
    let model: KVModel
    let stale: Bool
    let onPick: (String) -> Void
    let onToday: () -> Void
    let onCalendar: () -> Void
    let onOpen: (KajaRoot.Sub) -> Void
    let onMeal: (UUID) -> Void
    let onFactor: (KVFactor) -> Void
    let onAdd: (Int) -> Void
    var pending: [PendingDraft] = []
    var online = true
    var onCard: (PendingCardAction, PendingDraft) -> Void = { _, _ in }
    /// nil = no running Rutin, so there is no weekly menu.
    var menu: EvadMenuStore?
    var onWeek: (KajaRoot.Week) -> Void = { _ in }
    var onRefresh: (@Sendable () async -> Void)?
    @State private var grams = true
    @State private var allFactors = false
    @Environment(\.openAccount) private var openAccount
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        GLScaffold(page: "Étel", tint: .etel, onCalendar: onCalendar, onSettings: { openAccount() },
                   backToToday: model.isToday ? nil : onToday, onRefresh: onRefresh) {
            GLCore(days: coreDays, tint: .etel, onPick: onPick,
                   onWeek: { onPick(GLDates.swipe(from: model.date, by: $0, lockFuture: true)) })
            if stale { GLStaleLine("Nincs net — a legutóbb mentett állapot") }
            glance.id("glance")
            searchDoor.glReveal(0)
            if !pending.isEmpty { KajaJobCards(cards: pending, online: online, onAction: onCard).glReveal(1) }
            macros.glReveal(1).id("makrok")
            smallTiles.glReveal(2)
            energy.glReveal(3).id("energia")
            goals.glReveal(4).id("celok")
            if let menu { weekDoors(menu).glReveal(5).id("het") }
            if !model.meals.isEmpty { glucose.id("vercukor") }
            factors.id("tenyezok")
            timeline.id("idovonal")
        }
    }

    // MARK: - The week core: each day's score as its band

    private var coreDays: [GLCoreDay] {
        let byDay = Dictionary(model.week.map { ($0.date, $0) }, uniquingKeysWith: { a, _ in a })
        return GLDates.week(selected: model.date, lockFuture: true,
                            level: { byDay[$0]?.score.map { Double($0) / 100 } },
                            note: { d in byDay[d].map { $0.score.map { "pontszám \($0)" } ?? ($0.locked ? "zárva" : "nincs pontszám") } })
    }

    // MARK: - Glance: the sentence, the score lens, the energy

    private var sentence: String {
        if model.locked {
            return model.isToday ? "Rögzíts még \(maThousands(model.kcalToUnlock)) kcal-t a mai pontszámhoz." : "Kevés rögzítés ezen a napon."
        }
        if model.score != nil { return model.summary }
        return model.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzítés."
    }

    private var glance: some View {
        let share = Double(model.eaten) / Double(max(model.kcalGoal, 1))
        let stack = typeSize.isAccessibilitySize
        let lens = Button { onOpen(.score) } label: {
            GLLens(value: model.locked ? nil : model.score.map { Double($0) / 100 },
                   text: model.locked ? "–" : model.score.map { "\($0)" } ?? "–",
                   caption: model.locked ? "zárva" : nil,
                   tint: .etel, size: stack ? 132 : 148, aim: .reach)
        }
        .buttonStyle(GLPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.locked ? "Pontszám: zárva" : model.score.map { "Pontszám: \($0)\(model.dayWord.map { ", \($0)" } ?? "")" } ?? "Pontszám: nincs adat")
        .accessibilityHint("Megnyitja, miből áll a pontszám")
        .accessibilityAddTraits(.isButton)
        let energy = VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(maThousands(model.eaten)).font(GLType.numberXL).monospacedDigit().foregroundStyle(GL.ink)
                    .contentTransition(.numericText())
                Text("kcal").font(GLType.caption).foregroundStyle(GL.ink3)
            }
            .lineLimit(1).minimumScaleFactor(0.6)
            // the bar's end is 120 % of the target: the faint good range (±8 %) and an overshoot both show
            GLLevel(share / 1.2, tint: .etel, height: 9, aim: .band((0.92 / 1.2)...(1.08 / 1.2)))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Evett energia: \(model.eaten) a \(model.kcalGoal) kilokalóriából. \(remaining)")
        return VStack(alignment: .leading, spacing: GL.s5) {
            GLGlance(sentence, object: .pear, tint: .etel)
            if stack { VStack(alignment: .leading, spacing: GL.s5) { lens; energy } }
            else { HStack(alignment: .center, spacing: GL.s5) { lens; energy } }
        }
    }

    private var remaining: String {
        let left = model.kcalGoal - model.eaten
        if left > 0 { return "Még \(maThousands(left)) kcal fér bele" }
        if left == 0 { return "Pont a célnál" }
        return "\(maThousands(-left)) kcal a cél felett"
    }

    // MARK: - The search door: recipes, foods, pantry

    private var searchDoor: some View {
        Button { onOpen(.search) } label: {
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass").font(.system(size: 17, weight: .semibold)).foregroundStyle(GLTint.etel.strong)
                Text("Receptek, ételek, kamra").font(GLType.strong).foregroundStyle(GL.ink)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
            }
            .padding(.horizontal, 18).frame(minHeight: 58)
            .contentShape(.rect)
        }
        .buttonStyle(GLPressStyle())
        .glFrost(radius: 29, level: .high)
        .accessibilityHint("Megnyitja a kereső oldalt: keress, és egy érintéssel rögzítsd")
    }

    // MARK: - Macros: three lenses, grams or share of energy

    private var macros: some View {
        GLPane {
            VStack(alignment: .leading, spacing: GL.s4) {
                HStack {
                    Spacer(minLength: 8)
                    GLSegments([(value: true, title: "g"), (value: false, title: "%")], selection: $grams).frame(width: 104)
                }
                HStack(alignment: .top, spacing: GL.s3) {
                    macro(.fat, model.fat, model.fatGoal, kcalPer: 9)
                    macro(.carbs, model.carbs, model.carbsGoal, kcalPer: 4)
                    macro(.protein, model.protein, model.proteinGoal, kcalPer: 4, aim: .reach)
                }
            }
        }
    }

    private func macro(_ m: GLMacro, _ v: Double, _ goal: Double, kcalPer: Double, aim: GLAim = .none) -> some View {
        let total = model.fat * 9 + model.carbs * 4 + model.protein * 4
        let text = grams ? "\(Int(v))" : "\(Int((v * kcalPer / max(total, 1) * 100).rounded()))"
        return VStack(spacing: 6) {
            GLLens(value: goal > 0 ? v / goal : nil, text: text, unit: grams ? "g" : "%", tint: m.tint, size: 84, aim: aim)
            Image(systemName: m.symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(m.color)
                .frame(height: 20)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(m.word): \(Int(v)) gramm, cél \(Int(goal)) gramm")
    }

    // MARK: - Minőség · Vércukorhatás

    private var smallTiles: some View {
        let quality = small("rosette", "Minőség", model.locked ? nil : model.qualityWord.map(kajaSentence),
                            GLIconValue("hand.thumbsup.fill", "\(model.factors.filter { $0.points > 0 }.count)", label: "Pozitív tényező"),
                            model.qualityFraction)
        let glucose = small("waveform.path.ecg", "Vércukorhatás", model.locked ? nil : model.glucoseWord.map(kajaSentence),
                            GLIconValue("arrow.up.forward", "\(model.spikes)", label: "Várható kiugrás"),
                            max(0.05, 1 - Double(model.spikes) / 3))
        return Group {
            if typeSize.isAccessibilitySize { VStack(spacing: GL.s3) { quality; glucose } }
            else { HStack(alignment: .top, spacing: GL.s3) { quality; glucose }.fixedSize(horizontal: false, vertical: true) }
        }
    }

    private func small(_ symbol: String, _ title: String, _ value: String?, _ count: GLIconValue, _ fraction: Double) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                GLBead(symbol, tint: GLTint.etel.strong, size: 30)
                Text(title).glLabel(GL.ink2)
            }
            if value != nil {
                GLLevel(fraction, tint: .etel, height: 8, aim: .reach)
                count
            } else {
                Text("–").font(GLType.title).foregroundStyle(GL.ink3)
                if model.locked { Image(systemName: "lock.fill").font(.caption).foregroundStyle(GL.ink3) }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glFrost()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): \(value ?? (model.locked ? "zárva" : "nincs adat"))")
    }

    // MARK: - Energy balance: eaten against burned

    private var energy: some View {
        let net = model.net ?? model.eaten - (model.burned ?? 0)
        return GLPane {
            VStack(alignment: .leading, spacing: GL.s4) {
                HStack(alignment: .center, spacing: GL.s4) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(net > 0 ? "+\(maThousands(net))" : maThousands(net)).font(GLType.numberL).monospacedDigit()
                            .foregroundStyle(GL.ink)
                        Text("kcal").font(GLType.caption).foregroundStyle(GL.ink3)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(model.burned == nil ? "Evett energia, nincs mozgásadat: \(net) kilokalória" : "Nettó energia: \(net) kilokalória")
                    Spacer(minLength: 8)
                    VStack(alignment: .leading, spacing: 6) {
                        GLIconValue("flame", model.burned.map(maThousands) ?? "–", label: "Égetett", tint: GLTint.edzes.strong)
                        GLIconValue("fork.knife", maThousands(model.eaten), label: "Evett", tint: GLTint.etel.strong)
                    }
                }
                // the scale shows as soon as either side has a number (owner 2026-12-08)
                if model.burned != nil || model.eaten > 0 { GLNetScale(net: Double(net)) }
            }
        }
    }

    // MARK: - Goals

    private var goals: some View {
        let (met, of) = model.goalsMet
        return Button { onOpen(.goals) } label: {
            VStack(alignment: .leading, spacing: GL.s4) {
                HStack(spacing: 10) {
                    Image(systemName: "target").font(.system(size: 16, weight: .semibold)).foregroundStyle(GLTint.etel.strong)
                    GLSlices(count: of, filled: met, tint: GLTint(strong: GL.done, soft: GL.done.opacity(0.5)), height: 7)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Célok: \(met) a \(of)-ból teljesült")
                group(model.goalsEnergy)
                group(Array(model.goalsTarget.prefix(3)), more: model.goalsTarget.count - 3)
                group(model.goalsLimit)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(GLPressStyle())
        .glFrost()
        .accessibilityHint("Megnyitja a célok oldalát")
    }

    @ViewBuilder private func group(_ goals: [KVGoal], more: Int = 0) -> some View {
        if !goals.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(goals) { g in GLGoalLine(goal: g) }
                if more > 0 {
                    Text("+\(more)").font(GLType.caption).foregroundStyle(GL.ink3)
                        .accessibilityLabel("még \(more) cél")
                }
            }
        }
    }

    // MARK: - The week: menu and shopping list

    private func weekDoors(_ menu: EvadMenuStore) -> some View {
        VStack(alignment: .leading, spacing: GL.s3) {
            VStack(spacing: 0) {
                Button { onWeek(.menu) } label: {
                    GLRow("calendar", title: "Heti menü", note: menuLine(menu), tint: GLTint.etel.strong)
                        .padding(.horizontal, 16).padding(.vertical, 6)
                }
                .buttonStyle(GLPressStyle())
                if let l = menu.list {
                    let live = l.items.filter { !$0.removed }
                    GLDivider(inset: 68)
                    Button { onWeek(.list) } label: {
                        GLRow("basket", title: "Bevásárlólista",
                              note: live.isEmpty ? "–" : "\(live.count(where: \.checked)) / \(live.count)",
                              tint: GLTint.etel.strong)
                            .padding(.horizontal, 16).padding(.vertical, 6)
                    }
                    .buttonStyle(GLPressStyle())
                }
            }
            .glFrost()
        }
    }

    private func menuLine(_ menu: EvadMenuStore) -> String {
        guard let w = menu.week else { return menu.menuProblem == nil ? "Töltöm" : "Most nem tudom betölteni" }
        let when = menu.showsNextWeek ? "Jövő hét" : "E hét"
        return switch w.status {
        case "seeding": "Válaszd ki a recepteket hozzá"
        case "none": when + " · még nincs menü"
        case "proposed": when + " · jóváhagyásra vár"
        default: when + " · jóváhagyva"
        }
    }

    // MARK: - Glucose day curve (estimated)

    private var glucose: some View {
        GLPane {
            VStack(alignment: .leading, spacing: GL.s3) {
                HStack(spacing: 8) {
                    Text("Vércukorhatás").glLabel(GL.ink2).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    Text("becsült").glLabel().padding(.horizontal, 8).padding(.vertical, 4)
                        .background(Capsule().strokeBorder(GL.ink3.opacity(0.6), lineWidth: 1))
                }
                KVGlucoseCurve(meals: model.meals, from: 6, to: 23, now: model.nowHour ?? 23, onMeal: onMeal)
                    .frame(height: 120)
            }
        }
        .accessibilityHint("Zöld: szépen simít, borostyán: szelídebb domb, piros: megdobja")
    }

    // MARK: - Quality factors: the strongest first, all of them one tap away

    private var factors: some View {
        let all = KVFactor.all(model.factors)
        let short = 6
        return VStack(alignment: .leading, spacing: GL.s3) {
            GLSection("Minőségi tényezők", link: all.count > short ? (allFactors ? "Kevesebb" : "Mind a \(all.count)") : nil) {
                withAnimation(GLMotion.pick(GLMotion.component, reduce: reduce)) { allFactors.toggle() }
            }
            KVFactorList(factors: allFactors ? all : Array(all.prefix(short)), onTap: onFactor)
        }
    }

    // MARK: - The day's hours

    private var timeline: some View {
        VStack(alignment: .leading, spacing: GL.s3) {
            KVDayGrid(model: model, onMeal: onMeal, onAdd: onAdd)
        }
    }
}

/// The energy balance on one line: deficit to the left, surplus to the right, the day's bead on it.
struct GLNetScale: View {
    let net: Double
    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let w = geo.size.width
                let x = (min(max(net, -1500), 1500) + 1500) / 3000 * w
                ZStack(alignment: .leading) {
                    Capsule().fill(LinearGradient(colors: [GL.cyan.opacity(0.75), GL.track, GL.amber.opacity(0.75)],
                                                  startPoint: .leading, endPoint: .trailing))
                        .frame(height: 8)
                    Rectangle().fill(GL.ink3).frame(width: 1.5, height: 16).offset(x: w / 2 - 0.75)
                    Circle().fill(GL.frostHigh).frame(width: 22, height: 22)
                        .overlay(Circle().strokeBorder(GL.azure, lineWidth: 3))
                        .shadow(color: GL.shadow, radius: 5, y: 2)
                        .offset(x: x - 11)
                }
                .frame(height: 22)
            }
            .frame(height: 22)
        }
        .accessibilityHidden(true)
    }
}

/// The Étel page before its day is here: the frame with the header, and either bones or what went wrong.
struct GLEtelEmpty: View {
    let problem: FoodFetchError?
    let loading: Bool
    let day: String
    let onCalendar: () -> Void
    let onRetry: () -> Void
    @Environment(\.openAccount) private var openAccount
    private var waiting: Bool { (loading && problem == nil) || ReviewSwitch.holdLoading }

    var body: some View {
        GLScaffold(page: "Étel", tint: .etel, onCalendar: onCalendar, onSettings: { openAccount() }) {
            GLGlance(waiting ? "Töltöm a napot" : GLDates.headLine(day), object: .pear, tint: .etel)
            if waiting {
                GLSkeletonPage(label: "A nap betöltése folyamatban")
            } else {
                GLProblem(problem == .offline ? "Nincs net, és ez a nap még nincs elmentve." : "Most nem tudom betölteni a napot.",
                          symbol: problem == .offline ? "wifi.slash" : "exclamationmark.triangle", retry: onRetry)
            }
        }
    }
}

/// One goal: its name and value, the bar running toward green for a goal to reach and toward red for a limit.
struct GLGoalLine: View {
    let goal: KVGoal
    var body: some View {
        let v = goal.value
        let fraction = v.map { $0 / max(goal.goal, 0.0001) }
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(goal.name).font(GLType.text(13.5, .semibold, relativeTo: .footnote)).foregroundStyle(GL.ink)
                Spacer(minLength: 8)
                Text(v.map { "\(Int($0.rounded())) \(goal.unit)" } ?? "–").font(GLType.caption).monospacedDigit()
                    .foregroundStyle(GL.ink2)
            }
            GLLevel(fraction.map { min($0, 1.2) / (goal.kind == .limit ? 1.2 : 1) }, tint: .etel, height: 6,
                    aim: goal.kind == .limit ? .limit : .reach)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(goal.name): \(v.map { "\(Int($0.rounded()))" } ?? "nincs adat") a \(Int(goal.goal)) \(goal.unit)-ból\(goal.kind == .limit ? ", felső határ" : "")")
    }
}
