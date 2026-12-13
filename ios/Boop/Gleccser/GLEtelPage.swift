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
        GLScaffold(page: "Étel", shortDate: GLDates.short(model.date), tint: .etel, onCalendar: onCalendar, onRefresh: onRefresh) {
            GLHeader(page: "Étel", dateLine: GLDates.headLine(model.date), tint: .etel, object: .pear,
                     backToToday: model.isToday ? nil : onToday) {
                GLIconButton("calendar", label: "Naptár", action: onCalendar)
                GLIconButton("person.crop.circle", label: "Fiók") { openAccount() }
            }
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
                   caption: model.locked ? "zárva" : model.dayWord ?? (model.score == nil ? "nincs adat" : nil),
                   tint: .etel, size: stack ? 132 : 148)
        }
        .buttonStyle(GLPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.locked ? "Pontszám: zárva" : model.score.map { "Pontszám: \($0)\(model.dayWord.map { ", \($0)" } ?? "")" } ?? "Pontszám: nincs adat")
        .accessibilityHint("Megnyitja, miből áll a pontszám")
        .accessibilityAddTraits(.isButton)
        let energy = VStack(alignment: .leading, spacing: 10) {
            Text("Evett energia").glLabel()
            VStack(alignment: .leading, spacing: 0) {
                Text(maThousands(model.eaten)).font(GLType.numberXL).monospacedDigit().foregroundStyle(GL.ink)
                    .contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.6)
                Text("/ \(maThousands(model.kcalGoal)) kcal").font(GLType.callout).foregroundStyle(GL.ink2)
            }
            GLLevel(share, tint: .etel, height: 9, over: share > 1.08)
            Text(remaining).font(GLType.caption).foregroundStyle(GL.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Evett energia: \(model.eaten) a \(model.kcalGoal) kilokalóriából. \(remaining)")
        return VStack(alignment: .leading, spacing: GL.s5) {
            Text(sentence).font(GLType.reading).foregroundStyle(GL.ink).fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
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
                VStack(alignment: .leading, spacing: 1) {
                    Text("Receptek, ételek, kamra").font(GLType.strong).foregroundStyle(GL.ink)
                    Text("Keress, és egy érintéssel rögzítsd").font(GLType.caption).foregroundStyle(GL.ink3)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Image(systemName: "arrow.right").font(.footnote.weight(.bold)).foregroundStyle(GL.ink3)
            }
            .padding(.horizontal, 18).frame(minHeight: 58)
            .contentShape(.rect)
        }
        .buttonStyle(GLPressStyle())
        .glFrost(radius: 29, level: .high)
        .accessibilityHint("Megnyitja a kereső oldalt")
    }

    // MARK: - Macros: three lenses, grams or share of energy

    private var macros: some View {
        GLPane {
            VStack(alignment: .leading, spacing: GL.s4) {
                HStack {
                    Text("Makrók").font(GLType.title).foregroundStyle(GL.ink).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    GLSegments([(value: true, title: "g"), (value: false, title: "%")], selection: $grams).frame(width: 104)
                }
                HStack(alignment: .top, spacing: GL.s3) {
                    macro("Zsír", model.fat, model.fatGoal, kcalPer: 9, color: GL.fat)
                    macro("Szénhidrát", model.carbs, model.carbsGoal, kcalPer: 4, color: GL.carbs)
                    macro("Fehérje", model.protein, model.proteinGoal, kcalPer: 4, color: GL.protein)
                }
            }
        }
    }

    private func macro(_ name: String, _ v: Double, _ goal: Double, kcalPer: Double, color: Color) -> some View {
        let total = model.fat * 9 + model.carbs * 4 + model.protein * 4
        let text = grams ? "\(Int(v))" : "\(Int((v * kcalPer / max(total, 1) * 100).rounded()))"
        return VStack(spacing: 8) {
            GLLens(value: goal > 0 ? v / goal : nil, text: text, unit: grams ? "g" : "%",
                   tint: GLTint(strong: color, soft: color.opacity(0.5)), size: 84)
            VStack(spacing: 1) {
                Text(name).font(GLType.strong).foregroundStyle(GL.ink).lineLimit(1).minimumScaleFactor(0.7)
                Text("cél \(Int(goal)) g").font(GLType.text(12.5, .medium, relativeTo: .caption)).foregroundStyle(GL.ink3)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name): \(Int(v)) gramm, cél \(Int(goal)) gramm")
    }

    // MARK: - Minőség · Vércukorhatás

    private var smallTiles: some View {
        let quality = small("rosette", "Minőség", model.locked ? nil : model.qualityWord.map(kajaSentence),
                            "\(model.factors.filter { $0.points > 0 }.count) pozitív tényező", model.qualityFraction)
        let glucose = small("waveform.path.ecg", "Vércukorhatás", model.locked ? nil : model.glucoseWord.map(kajaSentence),
                            model.spikes == 0 ? "nem volt nagy kiugrás" : "\(model.spikes) várható kiugrás",
                            max(0.05, 1 - Double(model.spikes) / 3))
        return Group {
            if typeSize.isAccessibilitySize { VStack(spacing: GL.s3) { quality; glucose } }
            else { HStack(alignment: .top, spacing: GL.s3) { quality; glucose }.fixedSize(horizontal: false, vertical: true) }
        }
    }

    private func small(_ symbol: String, _ title: String, _ value: String?, _ sub: String, _ fraction: Double) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                GLBead(symbol, tint: GLTint.etel.strong, size: 30)
                Text(title).glLabel(GL.ink2)
            }
            if let value {
                Text(value).font(GLType.title).foregroundStyle(GL.ink).lineLimit(2).minimumScaleFactor(0.7)
                GLLevel(fraction, tint: .etel, height: 6)
                Text(sub).font(GLType.caption).foregroundStyle(GL.ink3).fixedSize(horizontal: false, vertical: true)
            } else {
                Text("–").font(GLType.title).foregroundStyle(GL.ink3)
                Text(model.locked ? "zárva" : "nincs adat").font(GLType.caption).foregroundStyle(GL.ink3)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glFrost()
        .accessibilityElement(children: .combine)
    }

    // MARK: - Energy balance: eaten against burned

    private var energy: some View {
        let net = model.net ?? model.eaten - (model.burned ?? 0)
        return GLPane {
            VStack(alignment: .leading, spacing: GL.s4) {
                HStack(alignment: .top, spacing: GL.s4) {
                    GLStat(model.burned == nil ? "Evett energia (nincs mozgásadat)" : "Nettó energia",
                           value: maThousands(net), unit: "kcal", big: true)
                    Spacer(minLength: 8)
                    GLStat("Égetett", value: model.burned.map(maThousands) ?? "–")
                    GLStat("Evett", value: maThousands(model.eaten))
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
                HStack(spacing: 8) {
                    Text("Célok").font(GLType.title).foregroundStyle(GL.ink)
                    Spacer(minLength: 8)
                    GLStatus("\(met) / \(of) teljesült", kind: met == of && of > 0 ? .good : .neutral)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(GL.ink3)
                }
                group("Energia és makrók", model.goalsEnergy)
                group("Érd el", Array(model.goalsTarget.prefix(3)), more: model.goalsTarget.count - 3)
                group("Ne lépd túl", model.goalsLimit)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(GLPressStyle())
        .glFrost()
        .accessibilityHint("Megnyitja a célok oldalát")
    }

    @ViewBuilder private func group(_ title: String, _ goals: [KVGoal], more: Int = 0) -> some View {
        if !goals.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(title).glLabel()
                    Spacer()
                    if more > 0 { Text("+\(more) további cél").font(GLType.text(12, .medium, relativeTo: .caption)).foregroundStyle(GL.ink3) }
                }
                ForEach(goals) { g in KVGoalBar(goal: g, compact: true) }
            }
        }
    }

    // MARK: - The week: menu and shopping list

    private func weekDoors(_ menu: EvadMenuStore) -> some View {
        VStack(alignment: .leading, spacing: GL.s3) {
            GLSection("A heted")
            VStack(spacing: 0) {
                Button { onWeek(.menu) } label: {
                    GLRow("calendar", title: "Heti menü", note: menuLine(menu), tint: GLTint.etel.strong, arrow: true)
                        .padding(.horizontal, 16).padding(.vertical, 6)
                }
                .buttonStyle(GLPressStyle())
                if let l = menu.list {
                    let live = l.items.filter { !$0.removed }
                    GLDivider(inset: 68)
                    Button { onWeek(.list) } label: {
                        GLRow("basket", title: "Bevásárlólista",
                              note: live.isEmpty ? "Még üres" : "\(live.count(where: \.checked)) / \(live.count) a kosárban",
                              tint: GLTint.etel.strong, arrow: true)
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
                    Text("Vércukorhatás ma").font(GLType.title).foregroundStyle(GL.ink).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    Text("becsült").glLabel().padding(.horizontal, 8).padding(.vertical, 4)
                        .background(Capsule().strokeBorder(GL.ink3.opacity(0.6), lineWidth: 1))
                }
                KVGlucoseCurve(meals: model.meals, from: 6, to: 23, now: model.nowHour ?? 23, onMeal: onMeal)
                    .frame(height: 120)
                HStack(spacing: 14) {
                    legend(GL.done, "szépen simít")
                    legend(GL.amber, "szelídebb domb")
                    legend(GL.worse, "megdobja")
                }
            }
        }
    }

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(c).frame(width: 7, height: 7)
            Text(t).font(GLType.text(12, .medium, relativeTo: .caption2)).foregroundStyle(GL.ink3)
        }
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
            GLSection("Idővonal")
            if model.meals.isEmpty {
                Text(model.isToday ? "Még nem rögzítettél ma. Az órák melletti + jellel bármikorra beírhatod." : "Erre a napra nincs rögzített étkezés.")
                    .font(GLType.callout).foregroundStyle(GL.ink3).frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)
            }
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
            HStack {
                ForEach(["−1500", "−750", "0", "+750", "+1500"], id: \.self) { t in
                    Text(t).font(GLType.text(11.5, .medium, relativeTo: .caption2)).monospacedDigit().foregroundStyle(GL.ink3)
                    if t != "+1500" { Spacer() }
                }
            }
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
        GLScaffold(page: "Étel", shortDate: GLDates.short(day), tint: .etel, onCalendar: onCalendar) {
            GLHeader(page: "Étel", dateLine: waiting ? "Töltöm a napot" : GLDates.headLine(day), tint: .etel, object: .pear) {
                GLIconButton("calendar", label: "Naptár", action: onCalendar)
                GLIconButton("person.crop.circle", label: "Fiók") { openAccount() }
            }
            if waiting {
                GLSkeletonPage(label: "A nap betöltése folyamatban")
            } else {
                GLProblem(problem == .offline ? "Nincs net, és ez a nap még nincs elmentve." : "Most nem tudom betölteni a napot.",
                          symbol: problem == .offline ? "wifi.slash" : "exclamationmark.triangle", retry: onRetry)
            }
        }
    }
}
