import SwiftUI
import BoopCore
import BoopDesign

/// ATLAS · Fényasztal (mezo-r36n9.434): **Étel** on the light table. `KajaRoot` keeps all the wiring (the day's store,
/// the composer, the meal / recipe / pantry pages, capture cards, undo, the weekly menu); this is only the second
/// composition of `KajaPage` — the same init, the same closures. The bowl on the stage with the day's three numbers
/// beside it, the doors to the rooms this page owns, then the day as a wall of instruments.
struct FAEtelPage: View {
    let model: KVModel
    let stale: Bool
    let onClose: () -> Void
    let onPick: (String) -> Void
    let onCalendar: () -> Void
    let onOpen: (KajaRoot.Sub) -> Void
    let onMeal: (UUID) -> Void
    let onFactor: (KVFactor) -> Void
    let onAdd: (Int) -> Void
    var pending: [PendingDraft] = []
    var online = true
    var onCard: (PendingCardAction, PendingDraft) -> Void = { _, _ in }
    var menu: EvadMenuStore?
    var onWeek: (KajaRoot.Week) -> Void = { _ in }
    @State private var grams = true
    @State private var arrived = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var day: Date { faDate(model.date) ?? Date() }

    /// The server's week: a ring of marks — scored days lit, a locked day with a dot.
    private var week: [FAWeekDay] {
        let byDate = model.week.reduce(into: [String: KajaDay.WeekDay]()) { $0[$1.date] = $1 }
        return faWeek(of: day, mark: { id in
            guard let w = byDate[id] else { return .none }
            return w.score != nil ? .done : (w.locked ? .dot : .none)
        }).map { d in
            var d = d
            if let w = byDate[d.id] {
                d.spoken += ", " + (w.score.map { "pontszám \($0)" } ?? (w.locked ? "zárva" : "nincs pontszám"))
            }
            return d
        }
    }

    var body: some View {
        FAPage(page: "Étel", day: day, week: week,
               onPick: { onPick(maDayString($0)) },
               onWeek: { onPick(maDayString(faWeekStep(from: day, by: $0))) },
               onCalendar: onCalendar,
               controls: { EmptyView() }) { proxy in
            stage(proxy)
            FADoors(doors: doors)
            VStack(spacing: FA.gap) {
                if !pending.isEmpty {
                    KajaJobCards(cards: pending, online: online, onAction: onCard).faArrive(0, shown: arrived)
                }
                if stale {
                    FAErrorRow("Nincs net — a legutóbb mentett állapot", icon: "wifi.slash", retry: nil).faArrive(1, shown: arrived)
                }
                dayPanel.faArrive(2, shown: arrived)
                qualityPair.faArrive(3, shown: arrived)
                mealsPanel.id("etkezesek").faArrive(4, shown: arrived)
                goalsPanel.id("celok").faArrive(5, shown: arrived)
                macrosPanel.faArrive(6, shown: arrived)
                netPanel.faArrive(7, shown: arrived)
                if !model.meals.isEmpty { glucosePanel.id("vercukor").faArrive(8, shown: arrived) }
                if let menu { menuPanel(menu).id("menu").faArrive(9, shown: arrived) }
                factorsPanel.id("tenyezok").faArrive(10, shown: arrived)
            }
            .padding(.horizontal, FA.margin)
        }
        .task { arrived = true }
    }

    // MARK: - Stage: the rail, the bowl, the three numbers

    private func stage(_ proxy: ScrollViewProxy) -> some View {
        FAStageRow(rail: rail, paused: scenePhase != .active,
                   onRail: { id in withAnimation(reduceMotion ? nil : FAMotion.nav) { proxy.scrollTo(id, anchor: .top) } }) {
            if let bowl = faImage("fa-holo-bowl") { FAHolo(bowl) } else { FAGlobe(paused: scenePhase != .active) }
        } cells: {
            keretCell
            proteinCell
            scoreCell
        }
        .padding(.horizontal, FA.margin)
    }

    /// Only the blocks that are on the page today.
    private var rail: [FARailItem] {
        var out = [FARailItem("etkezesek", "Étkezések", icon: "fork.knife"),
                   FARailItem("celok", "Célok", icon: "target"),
                   FARailItem("tenyezok", "Tényezők", icon: "rosette")]
        if !model.meals.isEmpty { out.insert(FARailItem("vercukor", "Vércukor", icon: "waveform.path.ecg"), at: 3) }
        if menu != nil { out.insert(FARailItem("menu", "Menü", icon: "calendar"), at: out.count - 1) }
        return out
    }

    /// Keret: the kcal left of the day's target; the dial is eaten / target.
    private var keretCell: some View {
        let goal = model.kcalGoal
        let left = goal - model.eaten
        return Group {
            if goal > 0 {
                FAScoreCell("Keret", value: "\(abs(left))", caption: left < 0 ? "kcal a keret fölött" : "kcal maradt",
                            fraction: Double(model.eaten) / Double(goal), tone: left < 0 ? .warm : .normal)
            } else {
                FAScoreCell("Keret", value: model.eaten > 0 ? "\(model.eaten)" : nil,
                            caption: model.eaten > 0 ? "kcal evett · nincs cél" : "nincs adat")
            }
        }
    }

    private var proteinCell: some View {
        let goal = model.proteinGoal
        return FAScoreCell("Fehérje", value: "\(Int(model.protein))",
                           caption: goal > 0 ? "g / \(Int(goal)) g" : "g",
                           fraction: goal > 0 ? model.protein / goal : nil)
    }

    private var scoreCell: some View {
        Button { FAHaptics.tap(); onOpen(.score) } label: {
            FAScoreCell("Pontszám", value: model.locked ? nil : model.score.map { "\($0)" },
                        caption: model.locked ? "zárva" : (model.score == nil ? "nincs adat" : model.dayWord),
                        fraction: model.locked ? nil : model.score.map { Double($0) / 100 })
        }
        .buttonStyle(FAPressStyle())
        .accessibilityHint("Megnyitja, miből áll a pontszám")
    }

    // MARK: - Doors

    private var doors: [FADoor] {
        var out = [FADoor(id: "kereses", title: "Keresés", icon: "magnifyingglass", note: "receptek, ételek, kamra",
                          image: "fa-tile-receptek", hint: "Megnyitja a kereső oldalt") { onOpen(.search) }]
        if let menu {
            out.append(FADoor(id: "menu", title: "Heti menü", icon: "calendar", note: kajaMenuLine(menu), image: "fa-tile-menu",
                              hint: "Megnyitja a heti menüt") { onWeek(.menu) })
            if let l = menu.list {
                let live = l.items.filter { !$0.removed }
                out.append(FADoor(id: "lista", title: "Bevásárlólista", icon: "cart",
                                  note: live.isEmpty ? "még üres" : "\(live.count(where: \.checked)) / \(live.count) a kosárban",
                                  image: "fa-tile-lista", hint: "Megnyitja a bevásárlólistát") { onWeek(.list) })
            }
        }
        return out
    }

    // MARK: - The wall

    /// The day in a sentence: what the score rests on (or what is missing for one).
    private var dayPanel: some View {
        Button { FAHaptics.tap(); onOpen(.score) } label: {
            FAPanel("A nap pontszáma", icon: "rosette", trailing: model.locked ? "zárva" : model.dayWord, arrow: true) {
                Group {
                    if model.locked {
                        if model.isToday {
                            Text("Rögzíts még \(model.kcalToUnlock) kcal-t a mai pontszámhoz.")
                        } else {
                            Text("Kevés rögzítés ezen a napon.")
                        }
                    } else if model.score != nil {
                        Text(model.summary)
                    } else {
                        Text(model.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzítés.")
                    }
                }
                .font(FAFont.body).foregroundStyle(FA.ink2).multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .buttonStyle(FAPressStyle())
        .accessibilityHint("Megnyitja, miből áll a pontszám")
    }

    /// Minőség · Vércukorhatás: one word each, a level, one line.
    private var qualityPair: some View {
        FAPair {
            small("Minőség", icon: "rosette", value: model.locked ? nil : model.qualityWord.map(kajaSentence),
                  sub: "\(model.factors.filter { $0.points > 0 }.count) pozitív tényező", fraction: model.qualityFraction)
        } right: {
            small("Vércukorhatás", icon: "waveform.path.ecg", value: model.locked ? nil : model.glucoseWord.map(kajaSentence),
                  sub: model.spikes == 0 ? "nem volt nagy kiugrás" : "\(model.spikes) várható kiugrás",
                  fraction: max(0.05, 1 - Double(model.spikes) / 3))
        }
    }

    private func small(_ title: String, icon: String, value: String?, sub: String, fraction: Double) -> some View {
        FAPanel(title, icon: icon) {
            VStack(alignment: .leading, spacing: 8) {
                if let value {
                    Text(value).font(FAFont.headline).foregroundStyle(FA.ink).lineLimit(2).minimumScaleFactor(0.7)
                    FAProgress(fraction)
                    Text(sub).font(FAFont.caption).foregroundStyle(FA.ink2).fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("–").font(FAFont.headline).foregroundStyle(FA.ink3)
                    Text(model.locked ? "zárva" : "nincs adat").font(FAFont.caption).foregroundStyle(FA.ink3)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: Meals

    private var mealsPanel: some View {
        let kcal = model.meals.reduce(0) { $0 + $1.kcal }
        return FAPanel("Étkezések", icon: "fork.knife",
                       trailing: model.meals.isEmpty ? nil : "\(model.meals.count) · \(kcal) kcal") {
            VStack(alignment: .leading, spacing: 12) {
                Button { FAHaptics.tap(); onAdd(model.isToday ? 23 : 12) } label: {
                    Label("Étkezés rögzítése", systemImage: "plus")
                }
                .buttonStyle(.fa(.primary, wide: true))
                .accessibilityHint("Megnyitja a rögzítést")
                hourChips
                if model.meals.isEmpty {
                    Text(model.isToday ? "Még nem rögzítettél ma. Az órák alatti gombokkal bármikorra beírhatod."
                                       : "Erre a napra nincs rögzített étkezés.")
                        .font(FAFont.body).foregroundStyle(FA.ink2).fixedSize(horizontal: false, vertical: true)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(model.meals.enumerated()), id: \.element.id) { i, m in
                            if i > 0 { Rectangle().fill(FA.lineSoft).frame(height: 1) }
                            mealRow(m)
                        }
                    }
                }
            }
        }
    }

    /// „+" on any hour: the composer stamped to that hour of the shown day.
    private var hourChips: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Másik órára").faMicro(FA.ink3)
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(6..<23, id: \.self) { h in
                        Button { FAHaptics.tap(); onAdd(h) } label: {
                            Text(String(format: "%02d:00", h)).font(FAFont.caption).monospacedDigit().foregroundStyle(FA.ink2)
                                .padding(.horizontal, 10).frame(minWidth: 62, minHeight: 44)
                                .background {
                                    RoundedRectangle(cornerRadius: FA.rChip, style: .continuous).fill(FA.cell)
                                        .overlay { RoundedRectangle(cornerRadius: FA.rChip, style: .continuous).strokeBorder(FA.lineSoft, lineWidth: 1) }
                                }
                                .contentShape(.rect)
                        }
                        .buttonStyle(FAPressStyle())
                        .accessibilityLabel("Étkezés rögzítése \(h) órára")
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private func mealRow(_ m: KVMeal) -> some View {
        Button { FAHaptics.tap(); onMeal(m.id) } label: {
            HStack(spacing: 10) {
                Text(KVModel.time(m.hour)).font(FAFont.caption).monospacedDigit().foregroundStyle(FA.ink2).frame(width: 44, alignment: .leading)
                Image(systemName: m.icon).font(.system(size: 15, weight: .light)).foregroundStyle(FA.light).frame(width: 20)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(m.name).font(FAFont.title).foregroundStyle(FA.ink).lineLimit(2).multilineTextAlignment(.leading)
                    (Text("\(m.kcal) kcal").foregroundStyle(FA.ink)
                     + Text("  F \(m.p)").foregroundStyle(FA.protein)
                     + Text("  Sz \(m.c)").foregroundStyle(FA.carbs)
                     + Text("  Zs \(m.f)").foregroundStyle(FA.fat))
                        .font(FAFont.caption).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 4)
                FARing(value: m.score.map { Double($0) / 100 }, tone: m.score == nil ? .nodata : .normal) {
                    Text(m.score.map { "\($0)" } ?? "–").font(FAFont.num(12, .regular, relativeTo: .caption)).monospacedDigit()
                        .foregroundStyle(m.score == nil ? FA.ink3 : FA.ink).minimumScaleFactor(0.6).lineLimit(1)
                }
                .frame(width: 38, height: 38)
                .accessibilityHidden(true)
            }
            .frame(minHeight: 52).contentShape(.rect)
        }
        .buttonStyle(FAPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(KVModel.time(m.hour)), \(m.name), \(m.kcal) kilokalória, fehérje \(m.p) gramm, szénhidrát \(m.c) gramm, zsír \(m.f) gramm"
                            + (m.score.map { ", pontszám \($0)" } ?? ""))
        .accessibilityHint("Megnyitja az étkezést")
    }

    // MARK: Goals and macros

    private var goalsPanel: some View {
        let (met, of) = model.goalsMet
        return Button { FAHaptics.tap(); onOpen(.goals) } label: {
            FAPanel("Kaja-célok", icon: "target", trailing: "\(met) / \(of) teljesült", arrow: true) {
                VStack(alignment: .leading, spacing: 14) {
                    goalGroup("Energia és makrók", model.goalsEnergy)
                    goalGroup("Érd el", Array(model.goalsTarget.prefix(3)), more: model.goalsTarget.count - 3)
                    goalGroup("Ne lépd túl", model.goalsLimit)
                }
            }
        }
        .buttonStyle(FAPressStyle())
        .accessibilityHint("Megnyitja a célokat")
    }

    @ViewBuilder private func goalGroup(_ title: String, _ goals: [KVGoal], more: Int = 0) -> some View {
        if !goals.isEmpty {
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Text(title).faMicro(FA.ink2)
                    Spacer(minLength: 4)
                    if more > 0 { Text("+\(more) további cél").faMicro(FA.ink3) }
                }
                ForEach(goals) { goalRow($0) }
            }
        }
    }

    private func goalRow(_ g: KVGoal) -> some View {
        let over = g.kind == .limit && (g.value ?? 0) > g.goal
        let fraction = g.goal > 0 ? min((g.value ?? 0) / g.goal, 1) : 0
        let tone: FATone = over ? .alert : (g.kind == .target && g.met == true ? .ok : .normal)
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(g.name).font(FAFont.body).foregroundStyle(FA.ink).lineLimit(1).minimumScaleFactor(0.8)
                if g.own { Text("saját cél").faMicro(FA.light) }
                Spacer(minLength: 4)
                if let v = g.value {
                    Text("\(faNum(v)) / \(faNum(g.goal)) \(g.unit)").font(FAFont.caption).monospacedDigit()
                        .foregroundStyle(over ? FA.alert : FA.ink2).lineLimit(1).minimumScaleFactor(0.7)
                } else {
                    Text("nincs adat").font(FAFont.caption).foregroundStyle(FA.ink3)
                }
            }
            FAProgress(g.value == nil ? 0 : fraction, marker: g.kind == .limit ? 1 : nil, tone: tone, height: 4)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(g.value.map { "\(g.name): \(faNum($0)) a \(faNum(g.goal)) \(g.unit)-ból" + (over ? ", a határ fölött" : "") }
                            ?? "\(g.name): nincs adat")
    }

    private var macrosPanel: some View {
        let total = model.fat * 9 + model.carbs * 4 + model.protein * 4
        return FAPanel("Makrók", icon: "chart.pie") {
            VStack(alignment: .leading, spacing: 10) {
                FASegmented([.init(true, "g"), .init(false, "%")], selection: $grams).frame(maxWidth: 140)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 14) { macroColumns(total) }
                    VStack(alignment: .leading, spacing: 12) { macroColumns(total) }
                }
            }
        }
    }

    @ViewBuilder private func macroColumns(_ total: Double) -> some View {
        macro("Zsír", model.fat, model.fatGoal, FA.fat, kcalPer: 9, total: total)
        macro("Szénhidrát", model.carbs, model.carbsGoal, FA.carbs, kcalPer: 4, total: total)
        macro("Fehérje", model.protein, model.proteinGoal, FA.protein, kcalPer: 4, total: total)
    }

    private func macro(_ name: String, _ v: Double, _ goal: Double, _ color: Color, kcalPer: Double, total: Double) -> some View {
        let value = grams ? "\(Int(v)) g" : "\(Int((v * kcalPer / max(total, 1) * 100).rounded())) %"
        return VStack(alignment: .leading, spacing: 5) {
            Text(name).faMicro(color).lineLimit(1).minimumScaleFactor(0.7)
            Text(value).font(FAFont.num(24, .regular, relativeTo: .title2)).monospacedDigit().foregroundStyle(FA.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
            FAProgress(goal > 0 ? v / goal : 0, color: color)
            Text("cél \(Int(goal)) g").font(FAFont.caption).foregroundStyle(FA.ink3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name): \(value), cél \(Int(goal)) gramm")
    }

    // MARK: Net energy

    private var netPanel: some View {
        let net = model.net ?? model.eaten - (model.burned ?? 0)
        return FAPanel("Nettó energia", icon: "bolt",
                       trailing: model.burned == nil ? "nincs mozgásadat" : nil) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        FAReadout("\(net)", unit: "kcal", size: 34)
                        Text(model.burned == nil ? "Evett energia (nincs mozgásadat)" : "Nettó energia")
                            .font(FAFont.caption).foregroundStyle(FA.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 4)
                    HStack(spacing: 14) {
                        FAStat("égetett", model.burned.map(String.init) ?? "–")
                        FAStat("evett", "\(model.eaten)")
                    }
                    .fixedSize()
                }
                // the scale shows as soon as either side has a number
                if model.burned != nil || model.eaten > 0 {
                    VStack(spacing: 2) {
                        FAProgress((min(max(Double(net), -1500), 1500) + 1500) / 3000, marker: 0.5)
                        HStack {
                            ForEach(["−1500", "−750", "0", "+750", "+1500"], id: \.self) { t in
                                Text(t).font(FAFont.micro).monospacedDigit().foregroundStyle(FA.ink3).lineLimit(1).minimumScaleFactor(0.6)
                                if t != "+1500" { Spacer(minLength: 0) }
                            }
                        }
                    }
                    .accessibilityHidden(true)
                }
            }
        }
    }

    // MARK: Glucose

    private var glucosePanel: some View {
        FAPanel("Vércukorhatás ma", icon: "waveform.path.ecg", trailing: "becsült") {
            VStack(alignment: .leading, spacing: 10) {
                FAGlucoseCurve(meals: model.meals, from: 6, to: 23, now: model.nowHour ?? 23, onMeal: onMeal)
                    .frame(height: 130)
                HStack(spacing: 14) {
                    legend(FA.ok, "szépen simít")
                    legend(FA.warm, "szelídebb domb")
                    legend(FA.alert, "megdobja")
                }
            }
        }
    }

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(c).frame(width: 7, height: 7).accessibilityHidden(true)
            Text(t).font(FAFont.caption).foregroundStyle(FA.ink3).lineLimit(1).minimumScaleFactor(0.7)
        }
    }

    // MARK: Weekly menu

    private func menuPanel(_ menu: EvadMenuStore) -> some View {
        FAPanel("Heti menü", icon: "calendar") {
            VStack(spacing: 0) {
                Button { FAHaptics.tap(); onWeek(.menu) } label: {
                    menuRow("Heti menü", kajaMenuLine(menu), icon: "calendar")
                }
                .buttonStyle(FAPressStyle())
                .accessibilityHint("Megnyitja a heti menüt")
                if let l = menu.list {
                    let live = l.items.filter { !$0.removed }
                    let checked = live.count(where: \.checked)
                    Rectangle().fill(FA.lineSoft).frame(height: 1)
                    Button { FAHaptics.tap(); onWeek(.list) } label: {
                        menuRow("Bevásárlólista", live.isEmpty ? "Még üres" : "\(checked) / \(live.count) a kosárban", icon: "cart",
                                level: live.isEmpty ? nil : Double(checked) / Double(live.count))
                    }
                    .buttonStyle(FAPressStyle())
                    .accessibilityHint("Megnyitja a bevásárlólistát")
                }
            }
        }
    }

    private func menuRow(_ title: String, _ line: String, icon: String, level: Double? = nil) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 17, weight: .light)).foregroundStyle(FA.light).frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(FAFont.title).foregroundStyle(FA.ink)
                Text(line).font(FAFont.caption).foregroundStyle(FA.ink2).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if let level { FAProgress(level, height: 3) }
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(FA.light)
                .accessibilityHidden(true)
        }
        .frame(minHeight: 48).contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    // MARK: Quality factors

    private var factorsPanel: some View {
        let all = KVFactor.all(model.factors)
        return FAPanel("Minőségi tényezők", icon: "rosette") {
            VStack(spacing: 0) {
                ForEach(Array(all.enumerated()), id: \.element.id) { i, f in
                    if i > 0 { Rectangle().fill(FA.lineSoft).frame(height: 1) }
                    factorRow(f)
                }
            }
        }
    }

    private func factorRow(_ f: KVFactor) -> some View {
        let pts = f.points.rounded()
        let text = pts > 0 ? "+\(Int(pts))" : (pts < 0 ? "−\(Int(abs(pts)))" : "0")
        let fraction = f.max > 0 ? min(abs(f.points) / f.max, 1) : 0
        return Button { FAHaptics.tap(); onFactor(f) } label: {
            HStack(spacing: 10) {
                Image(systemName: f.icon).font(.system(size: 14, weight: .light)).foregroundStyle(f.hasData ? FA.light : FA.ink3)
                    .frame(width: 22).accessibilityHidden(true)
                Text(f.name).font(FAFont.body).foregroundStyle(f.hasData ? FA.ink : FA.ink2).lineLimit(2)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 6)
                FAProgress(fraction, tone: f.points < 0 ? .alert : .normal, height: 4).frame(width: 64)
                    .opacity(f.hasData ? 1 : 0.3)
                Text(f.hasData ? text : "–").font(FAFont.num(15, .regular, relativeTo: .body)).monospacedDigit().lineLimit(1).fixedSize()
                    .foregroundStyle(f.points > 0 ? FA.ok : (f.points < 0 ? FA.alert : FA.ink3))
                    .frame(minWidth: 30, alignment: .trailing)
            }
            .frame(minHeight: 44).contentShape(.rect)
        }
        .buttonStyle(FAPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(f.hasData ? "\(f.name), \(text) pont" : "\(f.name), nincs adat")
        .accessibilityHint("Megnyitja a tényező oldalát")
    }
}

private func faNum(_ v: Double) -> String {
    v < 10 && v != floor(v) ? String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") : String(Int(v.rounded()))
}

// MARK: - The estimated glucose day line

/// The same curve as the other look (`glucoseDayCurve`), drawn in the wall's light: gaps break the line, a dot per
/// meal at its time (tap = that meal), a „now" line on today.
private struct FAGlucoseCurve: View {
    let meals: [KVMeal]
    let from: Double
    let to: Double
    let now: Double
    let onMeal: (UUID) -> Void

    private func color(_ level: GlucoseLevel) -> Color {
        switch level { case .low: FA.ok; case .mid: FA.warm; case .high: FA.alert }
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height - 22
            let end = max(from, min(now, to))
            let values = glucoseDayCurve(meals: meals.map { (at: $0.hour, band: $0.glucose) }, from: from, to: end, step: 0.05)
            let pts: [CGPoint?] = values.enumerated().map { i, v in
                v.map { CGPoint(x: (Double(i) * 0.05 / (to - from)) * w, y: h - CGFloat($0) / 1.1 * (h - 8) - 4) }
            }
            let runs: [[CGPoint]] = pts.reduce(into: [[]]) { acc, p in
                if let p { acc[acc.count - 1].append(p) } else if !(acc.last?.isEmpty ?? true) { acc.append([]) }
            }.filter { $0.count > 1 }
            ZStack(alignment: .topLeading) {
                Path { p in p.move(to: CGPoint(x: 0, y: h - 4)); p.addLine(to: CGPoint(x: w, y: h - 4)) }
                    .stroke(FA.line, style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                Path { p in
                    for run in runs {
                        guard let first = run.first, let last = run.last else { continue }
                        p.move(to: CGPoint(x: first.x, y: h - 4))
                        run.forEach { p.addLine(to: $0) }
                        p.addLine(to: CGPoint(x: last.x, y: h - 4)); p.closeSubpath()
                    }
                }
                .fill(LinearGradient(colors: [FA.light.opacity(0.28), FA.light.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                Path { p in
                    for run in runs {
                        guard let first = run.first else { continue }
                        p.move(to: first); run.dropFirst().forEach { p.addLine(to: $0) }
                    }
                }
                .stroke(FA.light, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                .shadow(color: FA.glow(0.6), radius: 5)
                if now < to {
                    let nx = ((min(now, to) - from) / (to - from)) * w
                    Rectangle().fill(FA.ink3).frame(width: 1, height: h).position(x: nx, y: h / 2)
                }
                ForEach(meals) { m in
                    let x = ((m.hour - from) / (to - from)) * w
                    Button { FAHaptics.tap(); onMeal(m.id) } label: {
                        Circle().fill(m.glucose.map(color) ?? FA.ink3).frame(width: 11, height: 11)
                            .overlay(Circle().strokeBorder(FA.ground, lineWidth: 2))
                            .frame(width: 44, height: 44).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(m.name), \(KVModel.time(m.hour)), vércukorhatás: \(m.glucose?.word ?? "nincs adat")")
                    .position(x: x, y: h - 4)
                }
                ForEach([6, 10, 14, 18, 22], id: \.self) { hr in
                    Text("\(hr):00").font(FAFont.micro).monospacedDigit().foregroundStyle(FA.ink3)
                        .position(x: min(max((Double(hr) - from) / (to - from) * w, 16), w - 16), y: h + 13)
                }
                .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Becsült vércukorhatás a nap során, étkezésenként")
    }
}

// MARK: - First load and failure

/// The page before there is a day to show: the same frame with bones, or what went wrong and „Újra".
struct FAEtelEmptyState: View {
    let problem: FoodFetchError?
    let loading: Bool
    var date: String?
    let onPick: (String) -> Void
    let onCalendar: () -> Void
    let onRetry: () -> Void
    private var waiting: Bool { (loading && problem == nil) || ReviewSwitch.holdLoading }
    private var day: Date { date.flatMap(faDate) ?? Date() }

    var body: some View {
        FAPage(page: "Étel", day: day, week: faWeek(of: day),
               onPick: { onPick(maDayString($0)) },
               onWeek: { onPick(maDayString(faWeekStep(from: day, by: $0))) },
               onCalendar: onCalendar,
               controls: { EmptyView() }) { _ in
            VStack(spacing: FA.gap) {
                if waiting {
                    FASkeletonPanel("Keret", icon: "fork.knife", lines: 2)
                    FASkeletonPanel("Étkezések", icon: "fork.knife", lines: 4)
                    FASkeletonPanel("Kaja-célok", icon: "target", lines: 4)
                    FASkeletonPanel("Minőségi tényezők", icon: "rosette", lines: 3)
                } else {
                    FAErrorRow(problem == .offline ? "Nincs net, és ez a nap még nincs elmentve." : "Most nem tudom betölteni a napot.",
                               icon: problem == .offline ? "wifi.slash" : "exclamationmark.triangle", onRetry: onRetry)
                }
            }
            .padding(.horizontal, FA.margin)
            .padding(.top, 8)
        }
    }
}
