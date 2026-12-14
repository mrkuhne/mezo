import SwiftUI
import BoopCore
import BoopDesign

/// **Étel in the mist** — how I eat today and how it fits my life.
///
/// Glance: the day's score on the dial and the one porcelain tile (log a meal, or search). Explore: the day's
/// meals first (they were at the very bottom), the goals, the macros, quality and glucose, the energy balance,
/// the week's menu. Deep dive: every quality factor and the hour-by-hour timeline. A pure view over `KVModel`
/// with the food root's own callbacks — `KajaRoot` keeps every store, sheet and pushed page.
struct ParaEtelPage: View {
    let model: KVModel
    let today: String
    let stale: Bool
    let onPick: (String) -> Void
    let onCalendar: () -> Void
    let onOpen: (KajaRoot.Sub) -> Void
    let onMeal: (UUID) -> Void
    let onFactor: (KVFactor) -> Void
    let onAdd: (Int) -> Void
    /// A meal eaten now (the composer's own list of ways).
    let onLog: () -> Void
    var pending: [PendingDraft] = []
    var online = true
    var onCard: (PendingCardAction, PendingDraft) -> Void = { _, _ in }
    var menu: EvadMenuStore?
    var onWeek: (KajaRoot.Week) -> Void = { _ in }
    var refresh: (@Sendable () async -> Void)?

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var grams = true
    @State private var scrollTo: String?
    @State private var allFactors = false

    private static let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]

    private var week: [VKWeekDay] {
        model.week.enumerated().map { i, d in
            let number = String(Int(d.date.suffix(2)) ?? 0)
            let mark: VKWeekDay.Mark = d.score.map { .ring(Double($0) / 100) } ?? .none
            let spoken = d.score.map { "pontszám \($0)" } ?? (d.locked ? "zárva" : "nincs pontszám")
            return VKWeekDay(date: d.date, letter: Self.letters[i % 7], number: number, isToday: d.date == today,
                             isSelected: d.date == model.date, mark: mark, accessibility: "\(Self.letters[i % 7]) \(number), \(spoken)")
        }
    }

    var body: some View {
        PRPage(tone: .etel, title: "Étel", day: Para.headerDay(model.date, today: today), week: week,
               disabledDays: Set(model.week.map(\.date).filter { $0 > today }),
               onPickDay: onPick,
               onWeek: { step in
                   let to = EdzesFulBuild.shifted(model.date, days: 7 * step)
                   onPick(min(to, today))
               },
               onCalendar: onCalendar, onToday: { onPick(today) }, refresh: refresh, scrollTo: $scrollTo) {
            if stale {
                Label("Nincs net — a legutóbb mentett állapot", systemImage: "wifi.slash")
                    .font(.prLabel).foregroundStyle(PR.ink2).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12)
            }
            score.prArrive(0)
            action.prArrive(1)
            if !pending.isEmpty { KajaJobCards(cards: pending, online: online, onAction: onCard) }
            meals.prArrive(2)
            goals.prArrive(3)
            macros
            pair
            energy
            if !model.meals.isEmpty { glucose }
            if let menu { doors(menu) }
            PRSectionTitle("Minőségi tényezők")
            factors
            // the hour grid is its own timeline; its + beside each hour logs a meal for that hour
            KVDayGrid(model: model, onMeal: onMeal, onAdd: onAdd).id("timeline")
        }
    }

    // ── glance: the day's score ──────────────────────────────────────────────────────────────────────────

    private var score: some View {
        PRTile(.thin, openLabel: "Miből áll a pontszám", onOpen: { onOpen(.score) }) {
            VStack(alignment: .leading, spacing: 12) {
                Button { onOpen(.score) } label: {
                    ZStack(alignment: .bottom) {
                        PRDial(value: model.locked ? nil : model.score.map { Double($0) / 100 }, hue: PRTone.etel.accent) {
                            Image(systemName: model.locked ? "lock.fill" : "fork.knife").font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(PRTone.etel.accentInk)
                        }
                        VStack(spacing: 0) {
                            if let s = model.score, !model.locked { PRValue("\(s)", font: .prDisplay) }
                            else { Text(model.locked ? "zárva" : "nincs adat").font(.prHeadline).foregroundStyle(PR.ink2).padding(.bottom, 18) }
                        }
                        .padding(.bottom, 2)
                    }
                    .frame(height: 178).frame(maxWidth: 380).frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PRPressStyle(scale: 0.985))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Étel-pontszám" + (model.locked ? ", zárva" : model.score.map { ", \($0) pont" } ?? ", nincs adat")
                                    + (model.dayWord.map { ", \($0)" } ?? "")
                                    + (model.score != nil && !model.locked ? ". \(model.summary)" : ""))
                .accessibilityHint("Megnyitja, miből áll a pontszám")
                VStack(alignment: .leading, spacing: 4) {
                    if let w = model.dayWord { Text(kajaSentence(w)).font(.prHeadline).foregroundStyle(PR.ink) }
                    // the day's long summary sentence is in the dial's spoken label
                    if model.locked || model.score == nil {
                        caption.font(.prBody).foregroundStyle(PR.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private var caption: Text {
        if model.locked {
            return model.isToday
                ? Text("Rögzíts még \(Text("\(model.kcalToUnlock) kcal").bold().foregroundStyle(PR.ink))-t a mai pontszámhoz.")
                : Text("Kevés rögzítés ezen a napon.")
        }
        if model.score != nil { return Text(model.summary) }
        return Text(model.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzítés.")
    }

    // ── the one thing to do now (porcelain) ──────────────────────────────────────────────────────────────

    private var action: some View {
        PRTile(.porcelain) {
            VStack(alignment: .leading, spacing: 14) {
                let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
                row {
                    if model.isToday {
                        PRPill("Rögzítés", icon: "plus", wide: true, action: onLog).accessibilityLabel("Étkezés rögzítése")
                            .accessibilityHint("Mit ettél? Fotó, szöveg, vonalkód, recept vagy a kamrád")
                    } else {
                        PRPill("Idővonal", icon: "arrow.down", wide: true) { scrollTo = "timeline" }
                            .accessibilityLabel("Pótlás erre a napra")
                            .accessibilityHint("Az óránkénti idővonalhoz visz, ott válaszd ki az órát")
                    }
                    PRRoundButton("magnifyingglass", label: "Receptek, ételek, kamra keresése") { onOpen(.search) }
                        .accessibilityHint("Megnyitja a kereső oldalt")
                }
            }
        }
    }

    // ── explore: the day's meals ─────────────────────────────────────────────────────────────────────────

    private var meals: some View {
        PRTile(.glass, padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: "fork.knife").font(.system(size: 16, weight: .regular)).foregroundStyle(PRTone.etel.accent)
                    Spacer(minLength: 8)
                    PRValue("\(model.eaten)", unit: "/ \(model.kcalGoal) kcal", font: .pr(20, .regular, relativeTo: .title3))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Étkezések: \(model.eaten) a \(model.kcalGoal) kilokalóriából")
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, PR.pad).padding(.top, 18).padding(.bottom, 10)
                PRTrack(value: model.kcalGoal > 0 ? Double(model.eaten) / Double(model.kcalGoal) : 0, hue: PRTone.etel.accent)
                    .padding(.horizontal, PR.pad).padding(.bottom, 8).accessibilityHidden(true)
                if model.meals.isEmpty {
                    Text(model.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzített étkezés.")
                        .font(.prBody).foregroundStyle(PR.ink2).padding(.horizontal, PR.pad).padding(.bottom, 6)
                } else {
                    ForEach(model.meals) { m in
                        PRDivider().padding(.horizontal, PR.pad)
                        Button { onMeal(m.id) } label: { mealRow(m) }.buttonStyle(PRPressStyle(scale: 0.985))
                    }
                }
                PRDivider().padding(.horizontal, PR.pad)
                Button { scrollTo = "timeline" } label: {
                    Image(systemName: "arrow.down").font(.system(size: 13, weight: .semibold)).foregroundStyle(PR.ink2)
                        .frame(maxWidth: .infinity, minHeight: PR.touch + 4).contentShape(Rectangle())
                }
                .buttonStyle(PRPressStyle())
                .accessibilityLabel("Idővonal óránként")
                .accessibilityHint("Az óránkénti idővonalhoz visz, ahol bármelyik órára rögzíthetsz")
            }
        }
    }

    private func mealRow(_ m: KVMeal) -> some View {
        HStack(spacing: 12) {
            Text(KVModel.time(m.hour)).font(.prLabel).monospacedDigit().foregroundStyle(PR.ink3)
                .lineLimit(1).minimumScaleFactor(0.6).frame(minWidth: 44, alignment: .leading).fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .leading, spacing: 2) {
                Text(m.name).font(.prBody).foregroundStyle(PR.ink).lineLimit(2).multilineTextAlignment(.leading)
                Text("\(m.kcal) kcal · F \(m.p) g · Sz \(m.c) g · Zs \(m.f) g").font(.prCaption).monospacedDigit().foregroundStyle(PR.ink3)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer(minLength: 6)
            if let s = m.score {
                ZStack {
                    PRMiniDial(value: Double(s) / 100, hue: PRTone.etel.accent).frame(width: 34, height: 34)
                    Text("\(s)").font(.pr(12, .medium, relativeTo: .caption)).monospacedDigit().foregroundStyle(PR.ink)
                }
            }
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(PR.ink3)
        }
        .padding(.horizontal, PR.pad).padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(KVModel.time(m.hour)), \(m.name), \(m.kcal) kilokalória" + (m.score.map { ", pontszám \($0)" } ?? ""))
        .accessibilityAddTraits(.isButton)
    }

    // ── the goals ────────────────────────────────────────────────────────────────────────────────────────

    private var goals: some View {
        let (met, of) = model.goalsMet
        return PRTile(.glass, openLabel: "Célok megnyitása", onOpen: { onOpen(.goals) }) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 10) {
                    Image(systemName: "scope").font(.system(size: 16, weight: .regular)).foregroundStyle(PRTone.etel.accent).accessibilityHidden(true)
                    PRValue("\(met)", unit: "/ \(of)", font: .pr(20, .regular, relativeTo: .title3))
                }
                .padding(.trailing, 44)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Célok: \(met) / \(of) teljesült")
                .accessibilityAddTraits(.isHeader)
                goalGroup("Energia és makrók", model.goalsEnergy)
                goalGroup("Érd el", Array(model.goalsTarget.prefix(3)), more: model.goalsTarget.count - 3)
                goalGroup("Ne lépd túl", model.goalsLimit)
            }
        }
    }

    @ViewBuilder private func goalGroup(_ title: String, _ goals: [KVGoal], more: Int = 0) -> some View {
        if !goals.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(goals) { ParaGoalBar(goal: $0) }
                if more > 0 {
                    Text("+\(more)").font(.prCaption).monospacedDigit().foregroundStyle(PR.ink3)
                        .accessibilityLabel("\(more) további cél")
                }
            }
        }
    }

    // ── macros ───────────────────────────────────────────────────────────────────────────────────────────

    private var macros: some View {
        PRTile(.glass) {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Spacer()
                    HStack(spacing: 0) {
                        seg("g", grams, label: "Gramm") { grams = true }
                        seg("%", !grams, label: "Százalék") { grams = false }
                    }
                    .padding(3).background(Capsule().fill(.white.opacity(0.12)))
                }
                HStack(alignment: .top, spacing: 12) {
                    macro("Zsír", model.fat, model.fatGoal, PR.fat, kcalPer: 9)
                    macro("Szénhidrát", model.carbs, model.carbsGoal, PR.carbs, kcalPer: 4)
                    macro("Fehérje", model.protein, model.proteinGoal, PR.protein, kcalPer: 4)
                }
            }
        }
    }

    private func seg(_ t: String, _ on: Bool, label: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Text(t).font(.prLabel).foregroundStyle(on ? PR.onPorcelain : PR.ink2)
                .frame(width: 42, height: 32).background(Capsule().fill(on ? .white : .clear))
                .frame(minHeight: PR.touch).contentShape(Rectangle())
        }
        .buttonStyle(PRPressStyle())
        .accessibilityLabel(label).accessibilityAddTraits(on ? .isSelected : [])
    }

    private func macro(_ word: String, _ v: Double, _ goal: Double, _ hue: Color, kcalPer: Double) -> some View {
        let total = model.fat * 9 + model.carbs * 4 + model.protein * 4
        let text = grams ? "\(Int(v)) g" : "\(Int((v * kcalPer / max(total, 1) * 100).rounded())) %"
        return VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .bottom) {
                PRMiniDial(value: goal > 0 ? min(v / goal, 1) : 0, hue: hue, lineWidth: 4).frame(height: 54).frame(maxWidth: 96)
                Text(text).font(.pr(19, .regular, relativeTo: .title3)).monospacedDigit().foregroundStyle(PR.ink)
                    .lineLimit(1).minimumScaleFactor(0.7).contentTransition(.numericText())
            }
            .prAnimation(PRMotion.component, value: grams)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) { Circle().fill(hue).frame(width: 7, height: 7); Text(word).font(.prLabel).foregroundStyle(PR.ink) }
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(word): \(text), cél \(Int(goal)) gramm")
    }

    // ── quality and glucose, side by side ────────────────────────────────────────────────────────────────

    private var pair: some View {
        let stacked = typeSize >= .xxLarge
        let layout = stacked ? AnyLayout(VStackLayout(spacing: PR.gap)) : AnyLayout(HStackLayout(alignment: .top, spacing: PR.gap))
        return layout {
            small("Minőség", value: model.locked ? nil : model.qualityWord.map(kajaSentence),
                  sub: "\(model.factors.filter { $0.points > 0 }.count) pozitív tényező", fraction: model.qualityFraction)
            small("Vércukorhatás", value: model.locked ? nil : model.glucoseWord.map(kajaSentence),
                  sub: model.spikes == 0 ? "nem volt nagy kiugrás" : "\(model.spikes) várható kiugrás",
                  fraction: max(0.05, 1 - Double(model.spikes) / 3))
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func small(_ title: String, value: String?, sub: String, fraction: Double) -> some View {
        PRTile(.glass, stretch: true) {
            VStack(alignment: .leading, spacing: 10) {
                Text(title).font(.prLabel).foregroundStyle(PR.ink3)
                if let value {
                    Text(value).font(.prNumberSmall).foregroundStyle(PR.ink).lineLimit(1).minimumScaleFactor(0.6)
                    PRTrack(value: fraction)
                } else {
                    Text("–").font(.prNumberSmall).foregroundStyle(PR.ink3)
                    Text(model.locked ? "zárva" : "nincs adat").font(.prCaption).foregroundStyle(PR.ink3)
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): \(value ?? (model.locked ? "zárva" : "nincs adat")), \(value == nil ? "" : sub)")
    }

    // ── energy balance ───────────────────────────────────────────────────────────────────────────────────

    private var energy: some View {
        let net = model.net ?? model.eaten - (model.burned ?? 0)
        return PRTile(.glass) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.burned == nil ? "Evett energia" : "Nettó energia").font(.prLabel).foregroundStyle(PR.ink3)
                        PRValue("\(net)", unit: "kcal")
                    }
                    Spacer(minLength: 8)
                    HStack(spacing: 16) {
                        side("flame", model.burned.map(String.init) ?? "–", "égetett")
                        side("fork.knife", "\(model.eaten)", "evett")
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel((model.burned == nil ? "Evett energia, nincs mozgásadat" : "Nettó energia") + ": \(net) kilokalória. Égetett \(model.burned.map(String.init) ?? "nincs adat"), evett \(model.eaten)")
                if model.burned != nil || model.eaten > 0 {
                    PRTrack(value: (min(max(Double(net), -1500), 1500) + 1500) / 3000, target: 0.5).accessibilityHidden(true)
                }
            }
        }
    }

    private func side(_ icon: String, _ v: String, _ t: String) -> some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 12, weight: .medium)).foregroundStyle(PR.ink2).accessibilityHidden(true)
                Text(v).font(.pr(18, .regular, relativeTo: .headline)).monospacedDigit().foregroundStyle(PR.ink)
            }
        }
        .accessibilityLabel(t)
    }

    // ── the estimated glucose curve (its own drawing, kept) ──────────────────────────────────────────────

    private var glucose: some View {
        PRTile(.glass) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Vércukorhatás ma").font(.prHeadline).foregroundStyle(PR.ink).accessibilityAddTraits(.isHeader)
                    Text("becsült").font(.prCaption).foregroundStyle(PR.ink2)
                        .padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().strokeBorder(PR.ink3, lineWidth: 1))
                    Spacer(minLength: 0)
                }
                KVGlucoseCurve(meals: model.meals, from: 6, to: 23, now: model.nowHour ?? 23, onMeal: onMeal).frame(height: 120)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 14) { glucoseLegend }
                    VStack(alignment: .leading, spacing: 6) { glucoseLegend }
                }
            }
        }
    }

    @ViewBuilder private var glucoseLegend: some View {
        legend(VKHue.kaja.strong, "szépen simít")
        legend(VK.terheles2, "szelídebb domb")
        legend(VK.terheles, "megdobja")
    }

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 5) { Circle().fill(c).frame(width: 7, height: 7); Text(t).font(.prCaption).foregroundStyle(PR.ink2) }
    }

    // ── the week: menu and shopping list ─────────────────────────────────────────────────────────────────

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

    private func doors(_ menu: EvadMenuStore) -> some View {
        let stacked = typeSize >= .xxLarge
        let layout = stacked ? AnyLayout(VStackLayout(spacing: PR.gap)) : AnyLayout(HStackLayout(alignment: .top, spacing: PR.gap))
        return layout {
            door("calendar", "Heti menü", menuLine(menu)) { onWeek(.menu) }
            if let l = menu.list {
                let live = l.items.filter { !$0.removed }
                door("basket", "Bevásárlólista", live.isEmpty ? "Még üres" : "\(live.count(where: \.checked)) / \(live.count) a kosárban") { onWeek(.list) }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func door(_ icon: String, _ title: String, _ line: String, _ action: @escaping () -> Void) -> some View {
        PRTile(.glass, openLabel: title, onOpen: action, stretch: true) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon).font(.system(size: 18, weight: .regular)).foregroundStyle(PRTone.etel.accent).accessibilityHidden(true)
                Spacer(minLength: 6)
                Text(title).font(.prHeadline).foregroundStyle(PR.ink)
                Text(line).font(.prLabel).foregroundStyle(PR.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
    }

    // ── deep dive: the quality factors ───────────────────────────────────────────────────────────────────

    private var factors: some View {
        let all = KVFactor.all(model.factors)
        let known = all.filter(\.hasData)
        let shown = allFactors || known.isEmpty ? all : known
        return PRTile(.glass, padding: 0) {
            VStack(spacing: 0) {
                ForEach(Array(shown.enumerated()), id: \.element.id) { i, f in
                    if i > 0 { PRDivider().padding(.horizontal, PR.pad) }
                    Button { onFactor(f) } label: { factorRow(f) }.buttonStyle(PRPressStyle(scale: 0.985))
                }
                if !known.isEmpty, known.count < all.count {
                    PRDivider().padding(.horizontal, PR.pad)
                    Button { withAnimation(PRMotion.component) { allFactors.toggle() } } label: {
                        HStack(spacing: 6) {
                            Text(allFactors ? "Csak a mai adatok" : "+\(all.count - known.count) tényező adat nélkül").font(.prLabel).foregroundStyle(PR.ink2)
                            Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(PR.ink3)
                                .rotationEffect(.degrees(allFactors ? 180 : 0))
                        }
                        .frame(maxWidth: .infinity, minHeight: PR.touch + 4).contentShape(Rectangle())
                    }
                    .buttonStyle(PRPressStyle())
                }
            }
        }
    }

    private func factorRow(_ f: KVFactor) -> some View {
        let v = f.points.rounded()
        let rounded = v > 0 ? "+\(Int(v))" : (v < 0 ? "−\(Int(abs(v)))" : "0")
        return HStack(spacing: 12) {
            Image(systemName: f.icon).font(.system(size: 15, weight: .medium)).foregroundStyle(f.hasData ? PR.ink : PR.ink3)
                .frame(width: 24).accessibilityHidden(true)
            Text(f.name).font(.prBody).foregroundStyle(f.hasData ? PR.ink : PR.ink2).lineLimit(1).minimumScaleFactor(0.75)
            Spacer(minLength: 6)
            KVFactorBar(points: f.points, max: f.max, limit: f.isLimit, hue: .white).frame(width: 64, height: 10)
                .opacity(f.hasData ? 1 : 0.35).accessibilityHidden(true)
            Text(f.hasData ? rounded : "–").font(.pr(15, .medium, relativeTo: .subheadline)).monospacedDigit().lineLimit(1).fixedSize()
                .foregroundStyle(f.points > 0 ? PR.better : (f.points < 0 ? PR.worse : PR.ink3))
                .frame(minWidth: 34, alignment: .trailing)
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(PR.ink3)
        }
        .padding(.horizontal, PR.pad).padding(.vertical, 13)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(f.name), " + (f.hasData ? "\(rounded) pont" : "nincs adat"))
        .accessibilityAddTraits(.isButton)
    }
}

/// One goal as a thin line: reach-goals fill toward the end, limits carry a notch at the end and turn red past it.
struct ParaGoalBar: View {
    let goal: KVGoal
    var body: some View {
        let over = goal.kind == .limit && (goal.value ?? 0) > goal.goal
        let fraction = goal.goal > 0 ? min((goal.value ?? 0) / goal.goal, 1) : 0
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(goal.name).font(.prLabel).foregroundStyle(PR.ink).lineLimit(1).minimumScaleFactor(0.8)
                if goal.own { Image(systemName: "person.fill").font(.system(size: 10)).foregroundStyle(PRTone.etel.accent).accessibilityLabel("saját cél") }
                Spacer(minLength: 6)
                if let v = goal.value {
                    Text("\(fmt(v)) / \(fmt(goal.goal)) \(goal.unit)").font(.prLabel).monospacedDigit()
                        .foregroundStyle(over ? PR.worse : PR.ink2).lineLimit(1)
                } else {
                    Text("–").font(.prLabel).foregroundStyle(PR.ink3).accessibilityLabel("nincs adat")
                }
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.16))
                    if goal.value != nil {
                        Capsule().fill(over ? PR.worse : (goal.kind == .limit ? Color.white.opacity(0.7) : .white))
                            .frame(width: max(geo.size.width * fraction, 4))
                    }
                    if goal.kind == .limit {
                        Rectangle().fill(.white.opacity(0.7)).frame(width: 1.5, height: 9).offset(x: geo.size.width - 1.5)
                    }
                }
            }
            .frame(height: 3)
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint(goal.kind == .limit ? "Ezt ne lépd túl" : "Ezt érd el")
    }
    private func fmt(_ v: Double) -> String {
        v < 10 && v != floor(v) ? String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") : String(Int(v.rounded()))
    }
}

/// The Étel place before its day is here: the mist with quiet bones, or the problem and a way to try again.
struct ParaEtelEmpty: View {
    let today: String
    let problem: FoodFetchError?
    let loading: Bool
    let onCalendar: () -> Void
    let onRetry: () -> Void
    private var waiting: Bool { (loading && problem == nil) || ReviewSwitch.holdLoading }

    var body: some View {
        PRPage(tone: .etel, title: "Étel", day: Para.headerDay(today, today: today), onCalendar: onCalendar) {
            if waiting {
                Group {
                    PRTile(.thin) { VStack(alignment: .leading, spacing: 14) { PRSkeleton(width: 120); PRSkeleton(height: 150); PRSkeleton(width: 220) } }
                    PRTile(.porcelain) { VStack(alignment: .leading, spacing: 12) { PRSkeleton(width: 140, height: 18); PRSkeleton(height: 44) } }
                    PRSkeletonTile(lines: 4)
                    PRSkeletonTile(lines: 3)
                }
                .accessibilityElement(children: .ignore).accessibilityLabel("Töltöm a napodat")
            } else {
                PRTile(.glass) {
                    PRProblem(problem == .offline ? "Nincs net, és ez a nap még nincs elmentve." : "Most nem tudom betölteni a napot.", retry: onRetry)
                }
            }
        }
    }
}
