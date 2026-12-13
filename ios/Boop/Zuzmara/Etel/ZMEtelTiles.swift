import SwiftUI
import BoopCore
import BoopDesign

// The Étel blocks of Atlas · Zúzmara (mezo-r36n9.439). Each keeps every control, line and state of the Kaja card it
// replaces (`KajaPage.swift`); only the look is the frost board's.

// MARK: - Minőség · Vércukorhatás

struct ZMEtelQualityPair: View {
    let model: KVModel
    var body: some View {
        ZMPair {
            small(.leaf, "Minőség", value: model.locked ? nil : model.qualityWord.map(kajaSentence),
                  sub: "\(model.factors.filter { $0.points > 0 }.count) pozitív tényező", fraction: model.qualityFraction)
        } b: {
            small(.wave, "Vércukorhatás", value: model.locked ? nil : model.glucoseWord.map(kajaSentence),
                  sub: model.spikes == 0 ? "nem volt nagy kiugrás" : "\(model.spikes) várható kiugrás",
                  fraction: max(0.05, 1 - Double(model.spikes) / 3))
        }
    }

    private func small(_ glyph: ZMGlyph, _ title: String, value: String?, sub: String, fraction: Double) -> some View {
        ZMTile(.milk, padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    ZMGlyphView(glyph, size: 15).foregroundStyle(ZM.glacier)
                    ZMLabel(title)
                }
                if let value {
                    Text(value).font(.system(.title2, design: .serif).weight(.medium)).foregroundStyle(ZM.ink)
                        .lineLimit(2).minimumScaleFactor(0.7)
                    ZMTicks(fraction, count: 20)
                    Text(sub).font(.footnote).foregroundStyle(ZM.ink2).fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("–").font(.system(.title2, design: .serif)).foregroundStyle(ZM.ink3)
                    Text(model.locked ? "zárva" : "nincs adat").font(.footnote).foregroundStyle(ZM.ink3)
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - the Étel window: one search door for recipes, foods and the pantry

struct ZMEtelSearchWindow: View {
    let onOpen: () -> Void
    var body: some View {
        Button(action: onOpen) {
            ZMWindow(.etel, height: 196) { Color.clear.frame(height: 1) }
            // the kit's scrim darkens only the lower half; the caption and title sit higher, on a pale winter sky
            .overlay {
                LinearGradient(colors: [.black.opacity(0.38), .black.opacity(0.12), .clear],
                               startPoint: .top, endPoint: .center)
                    .clipShape(RoundedRectangle(cornerRadius: ZM.radius, style: .continuous))
                    .allowsHitTesting(false)
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("RECEPTEK · ÉTELEK · KAMRA").font(.caption2.weight(.semibold)).tracking(1.4)
                        .foregroundStyle(.white.opacity(0.92))
                    Text("Keress, és egy érintéssel rögzítsd").font(.system(.title3, design: .serif).weight(.medium))
                        .foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                        .shadow(color: .black.opacity(0.35), radius: 4, y: 1)
                    HStack(spacing: 8) {
                        ZMGlyphView(.search, size: 16, weight: 1.8)
                        Text("Keresés").font(.subheadline.weight(.medium))
                        Spacer(minLength: 0)
                        ZMGlyphView(.chevron, size: 12, weight: 1.8)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14).frame(minHeight: 40)
                    .background(Capsule().fill(.ultraThinMaterial).opacity(0.85))
                    .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 1))
                    .environment(\.colorScheme, .dark)
                }
                .padding(16)
                // the window keeps its height; past this size the words would climb out of it (VoiceOver reads all)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            }
            .contentShape(.rect(cornerRadius: ZM.radius))
        }
        .buttonStyle(ZMPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Receptek, ételek, kamra. Keress, és egy érintéssel rögzítsd")
        .accessibilityHint("Megnyitja a kereső oldalt")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - the week: menu and shopping list

struct ZMEtelWeekTiles: View {
    let menu: EvadMenuStore
    let onOpen: (KajaRoot.Week) -> Void

    var body: some View {
        if let l = menu.list {
            ZMPair { menuTile } b: { listTile(l.items.filter { !$0.removed }) }
        } else {
            wideMenuTile
        }
    }

    /// The menu alone (no shopping list yet): one row across the board.
    private var wideMenuTile: some View {
        ZMTapTile(.milk, padding: 14, label: "Heti menü. \(menuLine)", hint: "Megnyitja a heti menüt", action: { onOpen(.menu) }) {
            HStack(spacing: 14) {
                ZMGlyphView(.calendar, size: 20).foregroundStyle(ZM.glacier)
                    .frame(width: 44, height: 44).background(Circle().fill(ZM.glacierSoft))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Heti menü").font(.headline).foregroundStyle(ZM.ink)
                    Text(menuLine).font(.footnote).foregroundStyle(ZM.ink2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                ZMGlyphView(.chevron, size: 13).foregroundStyle(ZM.ink3)
            }
        }
    }

    private var menuLine: String {
        guard let w = menu.week else { return menu.menuProblem == nil ? "Töltöm" : "Most nem tudom betölteni" }
        let when = menu.showsNextWeek ? "Jövő hét" : "E hét"
        return switch w.status {
        case "seeding": "Válaszd ki a recepteket hozzá"
        case "none": when + " · még nincs menü"
        case "proposed": when + " · jóváhagyásra vár"
        default: when + " · jóváhagyva"
        }
    }

    private var menuTile: some View {
        ZMTapTile(.milk, padding: 14, label: "Heti menü. \(menuLine)", hint: "Megnyitja a heti menüt", action: { onOpen(.menu) }) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    ZMGlyphView(.calendar, size: 18).foregroundStyle(ZM.glacier)
                    Spacer(minLength: 4)
                    ZMGlyphView(.chevron, size: 13).foregroundStyle(ZM.ink3)
                }
                Text("Heti menü").font(.headline).foregroundStyle(ZM.ink)
                Text(menuLine).font(.footnote).foregroundStyle(ZM.ink2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
        }
    }

    private func listTile(_ live: [EvadShoppingItem]) -> some View {
        let checked = live.count(where: \.checked)
        let line = live.isEmpty ? "Még üres" : "\(checked) / \(live.count) a kosárban"
        return ZMTapTile(.milk, padding: 14, label: "Bevásárlólista. \(line)", hint: "Megnyitja a bevásárlólistát",
                         action: { onOpen(.list) }) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    ZMGlyphView(.list, size: 18).foregroundStyle(ZM.glacier)
                    Spacer(minLength: 4)
                    if !live.isEmpty {
                        ZMCoin("\(checked)/\(live.count)", progress: Double(checked) / Double(live.count), size: 44)
                    } else {
                        ZMGlyphView(.chevron, size: 13).foregroundStyle(ZM.ink3)
                    }
                }
                Text("Bevásárlólista").font(.headline).foregroundStyle(ZM.ink).lineLimit(2).minimumScaleFactor(0.85)
                Text(line).font(.footnote).foregroundStyle(ZM.ink2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
        }
    }
}

// MARK: - Étel-célok

struct ZMEtelGoalsTile: View {
    let model: KVModel
    let onOpen: () -> Void
    var body: some View {
        let (met, of) = model.goalsMet
        ZMTapTile(.milk, hint: "Megnyitja az összes célt, ott módosíthatod is", action: onOpen) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 8) {
                    ZMGlyphView(.target, size: 18).foregroundStyle(ZM.glacier)
                    ZMLabel("Étel-célok")
                    Spacer(minLength: 4)
                    Text("\(met) / \(of) teljesült").font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(ZM.ink2)
                    ZMGlyphView(.chevron, size: 13).foregroundStyle(ZM.ink3)
                }
                group("Energia és makrók", model.goalsEnergy)
                group("Érd el", Array(model.goalsTarget.prefix(3)), more: model.goalsTarget.count - 3)
                group("Ne lépd túl", model.goalsLimit)
            }
        }
    }

    @ViewBuilder private func group(_ title: String, _ goals: [KVGoal], more: Int = 0) -> some View {
        if !goals.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    ZMLabel(title)
                    Spacer()
                    if more > 0 { Text("+\(more) további cél").font(.caption2).foregroundStyle(ZM.ink3) }
                }
                ForEach(goals) { g in ZMEtelGoalRow(goal: g) }
            }
        }
    }
}

struct ZMEtelGoalRow: View {
    let goal: KVGoal
    var body: some View {
        let over = goal.kind == .limit && (goal.value ?? 0) > goal.goal
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(goal.name).font(.subheadline.weight(.medium)).foregroundStyle(ZM.ink)
                if goal.own { ZMChip("saját cél") }
                Spacer(minLength: 6)
                if let v = goal.value {
                    Text("\(fmt(v)) / \(fmt(goal.goal)) \(goal.unit)").font(.footnote).monospacedDigit()
                        .foregroundStyle(over ? ZM.watch : ZM.ink2)
                } else {
                    Text("nincs adat").font(.footnote).foregroundStyle(ZM.ink3)
                }
            }
            if goal.value != nil { meter(over: over) } else { ZMMeter(0).opacity(0.5) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(over ? "a határ fölött" : "")
    }

    /// Reach: fills to the goal. Do not exceed: the limit sits at four fifths, so going over still shows how far.
    @ViewBuilder private func meter(over: Bool) -> some View {
        let v = goal.value ?? 0
        if goal.kind == .limit {
            let f = goal.goal > 0 ? min(v / goal.goal, 1.25) / 1.25 : 0
            ZMMeter(f, limit: 0.8, tint: over ? ZM.watch : ZM.steel)
        } else {
            ZMMeter(goal.goal > 0 ? min(v / goal.goal, 1) : 0, tint: goal.met == true ? ZM.good : nil)
        }
    }

    private func fmt(_ v: Double) -> String {
        v < 10 && v != floor(v) ? String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") : maThousands(Int(v.rounded()))
    }
}

// MARK: - Makrók (g / %)

struct ZMEtelMacroTile: View {
    let model: KVModel
    @State private var unit = 0   // 0 = g, 1 = %; page-local, as on the Kaja page
    @State private var segment = 0   // 0 = Ma, 1 = Hét
    @State private var week: HetWeek?
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.foodClient) private var food

    private struct Macro: Identifiable { let id: String; let name: String; let value: Double; let goal: Double; let kcalPer: Double }

    /// The week's daily means against the week's mean targets — only with all three averages (never a faked week).
    private var weekMacros: [Macro]? {
        guard let w = week, let p = w.averageProtein, let c = w.averageCarbs, let f = w.averageFat else { return nil }
        return [Macro(id: "protein", name: "Fehérje", value: Double(p), goal: Double(w.proteinTarget ?? 0), kcalPer: 4),
                Macro(id: "carbs", name: "Szénhidrát", value: Double(c), goal: Double(w.carbsTarget ?? 0), kcalPer: 4),
                Macro(id: "fat", name: "Zsír", value: Double(f), goal: Double(w.fatTarget ?? 0), kcalPer: 9)]
    }
    private var showsWeek: Bool { weekMacros != nil && segment == 1 }
    private var macros: [Macro] {
        if showsWeek, let weekMacros { return weekMacros }
        return [Macro(id: "protein", name: "Fehérje", value: model.protein, goal: model.proteinGoal, kcalPer: 4),
                Macro(id: "carbs", name: "Szénhidrát", value: model.carbs, goal: model.carbsGoal, kcalPer: 4),
                Macro(id: "fat", name: "Zsír", value: model.fat, goal: model.fatGoal, kcalPer: 9)]
    }

    var body: some View {
        ZMTile(.slate, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                ZMLabel("Makrók")
                if weekMacros != nil {
                    ZMSegment(["Ma", "Hét"], selection: $segment)
                        .accessibilityLabel("Időszak: \(segment == 0 ? "ma" : "a hét átlaga")")
                }
                ZMInsetCard(padding: 14) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text(showsWeek ? "Napi átlag a héten" : (model.isToday ? "Ma" : "Aznap")).font(.footnote.weight(.medium))
                                .foregroundStyle(ZM.ink2)
                            Spacer(minLength: 8)
                            ZMPillToggle(["g", "%"], selection: $unit)
                                .accessibilityLabel("Mértékegység: \(unit == 0 ? "gramm" : "százalék")")
                        }
                        if type.isAccessibilitySize {
                            VStack(alignment: .leading, spacing: 14) { ForEach(macros) { m in row(m) } }
                        } else {
                            HStack(alignment: .top, spacing: 10) { ForEach(macros) { m in column(m) } }
                        }
                    }
                }
            }
        }
        .task(id: model.date) { await loadWeek() }
        .onChange(of: weekMacros == nil) { _, none in if none { segment = 0 } }
    }

    /// The Mon–Sun week of the shown day as the Hét tab reads it; nothing on a failed read.
    private func loadWeek() async {
        guard let food, let start = ZMDay.date(NaploDays.week(containing: model.date).from) else { week = nil; return }
        if let w = try? await food.week(from: start) {
            week = hetWeek(w, scores: [:], today: ZMDay.today())
        } else { week = nil }
    }

    private func text(_ m: Macro) -> String {
        if unit == 0 { return "\(Int(m.value))" }
        let all = macros
        let total = all.reduce(0) { $0 + $1.value * $1.kcalPer }
        return "\(Int((m.value * m.kcalPer / max(total, 1) * 100).rounded()))"
    }
    private var unitWord: String { unit == 0 ? "g" : "%" }
    private func goalLine(_ m: Macro) -> String { m.goal > 0 ? "/ \(Int(m.goal)) g" : "nincs cél" }
    private func progress(_ m: Macro) -> Double? { m.goal > 0 ? min(m.value / m.goal, 1.2) / 1.2 : nil }

    private func column(_ m: Macro) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(m.name).font(.caption.weight(.semibold)).foregroundStyle(ZM.ink2).lineLimit(1).minimumScaleFactor(0.7)
            ZMNumeral(text(m), unit: unitWord, size: 28)
            Text(goalLine(m)).font(.caption).foregroundStyle(ZM.ink3).lineLimit(1).minimumScaleFactor(0.8)
            if let f = progress(m) { ZMMeter(f, limit: 1 / 1.2) } else { Color.clear.frame(height: 6) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y(m))
    }

    private func row(_ m: Macro) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(m.name).font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink)
                Spacer(minLength: 8)
                ZMNumeral(text(m), unit: unitWord, size: 28)
            }
            Text(goalLine(m)).font(.caption).foregroundStyle(ZM.ink3)
            if let f = progress(m) { ZMMeter(f, limit: 1 / 1.2) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y(m))
    }

    private func a11y(_ m: Macro) -> String {
        "\(m.name)\(showsWeek ? " napi átlag" : ""): \(unit == 0 ? "\(text(m)) gramm" : "\(text(m)) százalék")" +
            (m.goal > 0 ? ", cél \(Int(m.goal)) gramm" : "")
    }
}

// MARK: - Nettó energia

struct ZMEtelNetTile: View {
    let model: KVModel
    @Environment(\.dynamicTypeSize) private var type
    var body: some View {
        let net = model.net ?? model.eaten - (model.burned ?? 0)
        ZMTile(.milk) {
            VStack(alignment: .leading, spacing: 14) {
                ZMLabel(model.burned == nil ? "Evett energia" : "Nettó energia")
                if type.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 12) { number(net); sides }
                } else {
                    HStack(alignment: .bottom, spacing: 12) { number(net); Spacer(minLength: 4); sides }
                }
                if model.burned == nil {
                    Text("Nincs mozgásadat, ezért ez csak az evett energia.").font(.footnote).foregroundStyle(ZM.ink2)
                }
                // the scale shows as soon as either side has a number (owner 2026-12-08)
                if model.burned != nil || model.eaten > 0 { ZMEtelNetScale(net: Double(net)) }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func number(_ net: Int) -> some View {
        ZMNumeral(net > 0 && model.burned != nil ? "+" + maThousands(net) : maThousands(net), unit: "kcal", size: 44)
    }

    /// Burned is the bolt, eaten the flame (owner 2026-12-08).
    private var sides: some View {
        HStack(spacing: 16) {
            side(ZMEtelBolt().stroke(style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round)).frame(width: 16, height: 16),
                 model.burned.map(maThousands) ?? "–", "égetett")
            side(ZMGlyphView(.flame, size: 16), maThousands(model.eaten), "evett")
        }
    }

    private func side(_ icon: some View, _ v: String, _ t: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                icon.foregroundStyle(ZM.glacier).accessibilityHidden(true)
                Text(v).font(.headline).monospacedDigit().foregroundStyle(ZM.ink)
            }
            Text(t).font(.caption).foregroundStyle(ZM.ink3)
        }
    }
}

/// −1500 … +1500 around zero: a frost track, a glacier reach from zero to the day's net, a knob.
struct ZMEtelNetScale: View {
    let net: Double
    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { g in
                let w = g.size.width
                let x = (min(max(net, -1500), 1500) + 1500) / 3000 * w
                ZStack(alignment: .leading) {
                    Capsule().fill(ZM.frost).frame(height: 5)
                    Capsule().fill(ZM.glacier).frame(width: max(abs(x - w / 2), 2), height: 5).offset(x: min(x, w / 2))
                    Rectangle().fill(ZM.ink3).frame(width: 1, height: 12).offset(x: w / 2)
                    Circle().fill(ZM.milk).frame(width: 16, height: 16)
                        .overlay(Circle().strokeBorder(ZM.glacier, lineWidth: 2))
                        .offset(x: x - 8)
                }
                .frame(height: 16)
            }
            .frame(height: 16)
            HStack {
                ForEach(["−1500", "−750", "0", "+750", "+1500"], id: \.self) { t in
                    Text(t).font(.caption2).monospacedDigit().foregroundStyle(ZM.ink3)
                    if t != "+1500" { Spacer(minLength: 0) }
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityHidden(true)
    }
}

/// The burned-energy bolt in the kit's line weight (the kit has no bolt; owner rule: burned = bolt, eaten = flame).
struct ZMEtelBolt: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 24
        let o = CGPoint(x: rect.midX - 12 * s, y: rect.midY - 12 * s)
        let pts: [(CGFloat, CGFloat)] = [(13.5, 2.5), (5, 13.5), (11.5, 13.5), (10.5, 21.5), (19, 10.5), (12.5, 10.5)]
        var p = Path()
        p.move(to: CGPoint(x: o.x + pts[0].0 * s, y: o.y + pts[0].1 * s))
        for t in pts.dropFirst() { p.addLine(to: CGPoint(x: o.x + t.0 * s, y: o.y + t.1 * s)) }
        p.closeSubpath()
        return p
    }
}

// MARK: - Vércukorhatás: the estimated day line

struct ZMEtelGlucoseTile: View {
    let model: KVModel
    let onMeal: (UUID) -> Void
    private let from = 6.0, to = 23.0, step = 0.05

    private var values: [Double?] {
        let end = max(from, min(model.nowHour ?? to, to))
        let run = glucoseDayCurve(meals: model.meals.map { (at: $0.hour, band: $0.glucose) }, from: from, to: end, step: step)
        let full = Int(((to - from) / step).rounded()) + 1
        return run + Array(repeating: nil, count: max(0, full - run.count))   // the hours still ahead stay empty
    }

    var body: some View {
        ZMTile(.milk) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    ZMGlyphView(.wave, size: 16).foregroundStyle(ZM.glacier)
                    ZMLabel(model.isToday ? "Vércukorhatás ma" : "Vércukorhatás aznap")
                    Spacer(minLength: 4)
                    ZMChip("becsült")
                }
                chart.frame(height: 112)
                hours
                HStack(spacing: 14) {
                    legend(ZM.good, "szépen simít")
                    legend(ZM.steel, "szelídebb domb")
                    legend(ZM.watch, "megdobja")
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func color(_ level: GlucoseLevel?) -> Color {
        switch level { case .low: ZM.good; case .mid: ZM.steel; case .high: ZM.watch; case nil: ZM.ink3 }
    }

    private var chart: some View {
        ZStack {
            // a fixed 0…1.1 well (the curve's own cap), so a gentle day looks gentle and a spike looks like one
            ZMSpark(values, band: 0...1.1)
            GeometryReader { g in
                let w = g.size.width, h = g.size.height
                if let now = model.nowHour, now < to {
                    Rectangle().fill(ZM.ink3.opacity(0.6)).frame(width: 1, height: h)
                        .position(x: CGFloat((max(now, from) - from) / (to - from)) * w, y: h / 2)
                        .accessibilityHidden(true)
                }
                ForEach(model.meals) { m in
                    Button { onMeal(m.id) } label: {
                        Circle().fill(color(m.glucose)).frame(width: 12, height: 12)
                            .overlay(Circle().strokeBorder(ZM.milk, lineWidth: 2))
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(ZMPressStyle())
                    .accessibilityLabel("\(m.name), \(KVModel.time(m.hour)), vércukorhatás: \(m.glucose?.word ?? "nincs adat")")
                    .accessibilityHint("Megnyitja az étkezést")
                    .position(x: CGFloat((min(max(m.hour, from), to) - from) / (to - from)) * w, y: h - 3)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Becsült vércukorhatás a nap során, étkezésenként")
    }

    private var hours: some View {
        GeometryReader { g in
            ForEach([6, 10, 14, 18, 22], id: \.self) { hr in
                Text("\(hr):00").font(.caption2).monospacedDigit().foregroundStyle(ZM.ink3)
                    .position(x: min(max((Double(hr) - from) / (to - from) * g.size.width, 16), g.size.width - 16), y: 7)
            }
        }
        .frame(height: 14)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityHidden(true)
    }

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(c).frame(width: 7, height: 7)
            Text(t).font(.caption2).foregroundStyle(ZM.ink2).lineLimit(1).minimumScaleFactor(0.8)
        }
    }
}

// MARK: - Minőségi tényezők: every factor, each opens its page

struct ZMEtelFactors: View {
    let factors: [KVFactor]
    var today = true
    let onTap: (KVFactor) -> Void

    var body: some View {
        let known = factors.filter(\.hasData)
        let missing = factors.filter { !$0.hasData }
        VStack(alignment: .leading, spacing: ZM.gap) {
            ZMSectionHead("Minőségi tényezők")
            if !known.isEmpty {
                ZMTile(.milk, padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(known.enumerated()), id: \.element.id) { i, f in
                            if i > 0 { Rectangle().fill(ZM.hairline).frame(height: 1).padding(.leading, 70) }
                            Button { onTap(f) } label: { ZMEtelFactorRow(factor: f) }
                                .buttonStyle(ZMPressStyle(tick: false))
                                .accessibilityHint("Megnyitja a tényező oldalát")
                        }
                    }
                }
            }
            if !missing.isEmpty {
                ZMTile(.milk, padding: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            ZMLabel(today ? "Ma még nincs adat" : "Aznap nem volt adat")
                            Spacer()
                            Text("\(missing.count) tényező").font(.caption).foregroundStyle(ZM.ink3)
                        }
                        Text("Nem vonnak le: amihez nincs adat, kimarad, a többi súlya nő.")
                            .font(.footnote).foregroundStyle(ZM.ink2).fixedSize(horizontal: false, vertical: true)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8, alignment: .leading)],
                                  alignment: .leading, spacing: 0) {
                            ForEach(missing) { f in
                                Button { onTap(f) } label: {
                                    HStack(spacing: 6) {
                                        Circle().strokeBorder(ZM.frost, lineWidth: 1.2).frame(width: 9, height: 9)
                                        Text(f.name).font(.footnote.weight(.medium)).foregroundStyle(ZM.ink2)
                                            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                        Spacer(minLength: 0)
                                    }
                                    .frame(minHeight: 44).contentShape(.rect)
                                }
                                .buttonStyle(ZMPressStyle(tick: false))
                                .accessibilityLabel("\(f.name), nincs adat")
                                .accessibilityHint("Megnyitja a tényező oldalát")
                            }
                        }
                    }
                }
            }
        }
    }
}

/// One factor: its points as a coin (the ring = how much of its weight it reached), the name, the day's value.
struct ZMEtelFactorRow: View {
    let factor: KVFactor
    @Environment(\.dynamicTypeSize) private var type
    var body: some View {
        HStack(spacing: 14) {
            ZMCoin(rounded, progress: factor.max > 0 ? min(abs(factor.points) / factor.max, 1) : 0, size: 42,
                   ring: factor.points < 0 ? ZM.watch : (factor.points > 0 ? ZM.glacier : ZM.frost))
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            VStack(alignment: .leading, spacing: 2) {
                Text(factor.name).font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Text(factor.note).font(.footnote).foregroundStyle(ZM.ink2)
                    .lineLimit(type.isAccessibilitySize ? nil : 2)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 6)
            if factor.isLimit { ZMChip("határ") }
            ZMGlyphView(.chevron, size: 13).foregroundStyle(ZM.ink3)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(minHeight: 60)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(factor.name), \(spoken). \(factor.note)")
    }

    /// The list shows whole points; the factor page keeps the decimal.
    private var rounded: String {
        let v = factor.points.rounded()
        return v > 0 ? "+\(Int(v))" : (v < 0 ? "−\(Int(abs(v)))" : "0")
    }
    private var spoken: String {
        let v = Int(factor.points.rounded())
        return v > 0 ? "plusz \(v) pont" : (v < 0 ? "mínusz \(abs(v)) pont" : "0 pont")
    }
}

// MARK: - Idővonal: the whole day on an hour grid, „+" on every hour

struct ZMEtelDayGrid: View {
    let model: KVModel
    let onMeal: (UUID) -> Void
    let onAdd: (Int) -> Void
    private let hourHeight: CGFloat = 58
    private let cardHeight: CGFloat = 52
    private let from = 6, to = 23

    var body: some View {
        ZMTile(.milk, padding: 12) {
            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    ForEach(from..<to, id: \.self) { h in
                        HStack(spacing: 6) {
                            Text(String(format: "%02d:00", h)).font(.caption).monospacedDigit()
                                .foregroundStyle(ZM.ink3).frame(width: 40, alignment: .leading)
                            Button { onAdd(h) } label: {
                                ZMGlyphView(.plus, size: 12, weight: 1.8).foregroundStyle(ZM.glacier)
                                    .frame(width: 26, height: 26)
                                    .background(Circle().fill(ZM.glacierSoft))
                                    .frame(width: 44, height: 44).contentShape(Rectangle())
                            }
                            .buttonStyle(ZMPressStyle())
                            .accessibilityLabel("Étkezés rögzítése \(h) órára")
                            Rectangle().fill(ZM.hairline).frame(height: 1)
                        }
                        .frame(height: hourHeight, alignment: .top)
                    }
                }
                if let now = model.nowHour, now >= Double(from), now < Double(to) {
                    HStack(spacing: 0) {
                        Circle().fill(ZM.glacier).frame(width: 7, height: 7)
                        Rectangle().fill(ZM.glacier).frame(height: 1.5)
                    }
                    .offset(y: y(now) + 22 - 3.5).padding(.leading, 86)   // an hour's line sits 22 pt into its row
                    .accessibilityHidden(true)
                }
                ForEach(placed) { p in
                    Button { onMeal(p.meal.id) } label: { card(p.meal) }
                        .buttonStyle(ZMPressStyle())
                        .padding(.leading, 92).offset(y: p.top)
                        .accessibilityHint("Megnyitja az étkezést")
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func y(_ hour: Double) -> CGFloat {
        CGFloat(min(max(hour, Double(from)), Double(to) - 0.5) - Double(from)) * hourHeight
    }

    private struct Placed: Identifiable { let meal: KVMeal; let top: CGFloat; var id: UUID { meal.id } }

    /// Each meal at its time; two close meals stack instead of covering each other.
    private var placed: [Placed] {
        var out: [Placed] = []
        var floor: CGFloat = -.infinity
        for m in model.meals {
            let top = max(y(m.hour) + 22 - cardHeight / 2, floor)   // the card's middle on its time
            out.append(Placed(meal: m, top: top))
            floor = top + cardHeight + 4
        }
        return out
    }

    private func glyph(_ m: KVMeal) -> ZMGlyph {
        switch m.icon {
        case "cup.and.saucer.fill": .coffee
        case "mug.fill": .glass
        default: .etel
        }
    }

    private func card(_ m: KVMeal) -> some View {
        HStack(spacing: 10) {
            ZMGlyphView(glyph(m), size: 17).foregroundStyle(ZM.glacier)
                .frame(width: 32, height: 32).background(Circle().fill(ZM.glacierSoft))
            VStack(alignment: .leading, spacing: 2) {
                Text(m.name).font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink).lineLimit(1).minimumScaleFactor(0.8)
                Text("\(m.kcal) kcal · F \(m.p) · Sz \(m.c) · Zs \(m.f)").font(.caption2.weight(.medium)).monospacedDigit()
                    .foregroundStyle(ZM.ink2).lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer(minLength: 4)
            ZMCoin(m.score.map(String.init) ?? "–", progress: m.score.map { Double($0) / 100 }, size: 34)
        }
        .padding(.horizontal, 10)
        .frame(height: cardHeight)
        .background { ZMSurface(.tinted, radius: ZM.radiusSmall) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(KVModel.time(m.hour)), \(m.name), \(m.kcal) kilokalória, fehérje \(m.p), szénhidrát \(m.c), zsír \(m.f) gramm"
                            + (m.score.map { ", pontszám \($0)" } ?? ""))
    }
}

// MARK: - job cards: captures Atlas is still working on, or that wait for one look

struct ZMEtelJobCards: View {
    let cards: [PendingDraft]
    let online: Bool
    let onAction: (PendingCardAction, PendingDraft) -> Void
    @State private var discarding: PendingDraft?

    var body: some View {
        VStack(spacing: ZM.gap) {
            ForEach(cards) { card in
                ZMEtelJobCard(card: card, online: online) { action in
                    if action == .discard { discarding = card } else { onAction(action, card) }
                }
            }
        }
        .confirmationDialog("Biztosan elveted? A kártya és a fotó véglegesen törlődik.",
                            isPresented: Binding(get: { discarding != nil }, set: { if !$0 { discarding = nil } }),
                            titleVisibility: .visible) {
            Button("Elvetem", role: .destructive) { if let c = discarding { onAction(.discard, c) }; discarding = nil }
            Button("Mégsem", role: .cancel) { discarding = nil }
        }
    }
}

private struct ZMEtelJobCard: View {
    let card: PendingDraft
    let online: Bool
    let onAction: (PendingCardAction) -> Void

    var body: some View {
        ZMTile(.tinted) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    ZMGlyphView(glyph, size: 16).foregroundStyle(tint)
                    ZMLabel(label, ink: .secondary)
                    Spacer(minLength: 4)
                    Text(card.capturedAt, format: .dateTime.hour().minute()).font(.footnote).monospacedDigit().foregroundStyle(ZM.ink3)
                }
                Text(kajaJobTitle(card)).font(.system(.title3, design: .serif).weight(.medium)).foregroundStyle(ZM.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(kajaJobLine(card, online: online)).font(.subheadline).foregroundStyle(ZM.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                switch card.state {
                case .waiting:
                    if online {
                        ZMBone(height: 4).zmShimmer()
                            .accessibilityElement().accessibilityLabel("Atlas elemzi az étkezést")
                    }
                case .ready:
                    HStack(spacing: 10) {
                        ZMButton("Megnézem") { onAction(.edit) }
                        ZMButton("Elvetem", kind: .quiet) { onAction(.discard) }
                    }
                case .failed:
                    HStack(spacing: 10) {
                        ZMButton("Újra") { onAction(.retry) }
                        ZMButton("Elvetem", kind: .quiet) { onAction(.discard) }
                    }
                case .photoWaiting:
                    ZMButton("Fotó feltöltése") { onAction(.retryPhoto) }
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var glyph: ZMGlyph {
        switch card.state {
        case .waiting: online ? .atlas : .wave
        case .ready: .check
        case .failed: .close
        case .photoWaiting: .clock
        }
    }

    private var tint: Color {
        switch card.state {
        case .failed: ZM.watch
        case .ready: ZM.good
        default: ZM.glacier
        }
    }

    private var label: String {
        switch card.state {
        case .waiting: online ? "Atlas elemzi" : "A telefonon van"
        case .ready: "Kész · jóváhagyásra vár"
        case .failed: "Nem sikerült"
        case .photoWaiting: "A fotó még a telefonon van"
        }
    }
}

// MARK: - Kamra és beolvasott (barcode tickets)

/// „Kamra és beolvasott": the owner's pantry shelf as a swipeable row of ticket cards under a bare section head (never in
/// a card), page dots under it, and a „Vonalkód" quick action into the existing scanner. A food that came from a
/// scanned barcode carries its real digits, drawn as the ticket's barcode; the others show the kit glyph. Tapping a ticket
/// opens the Étel search page, where the classic app keeps its Kamra list and the food's own page. An empty or unread
/// pantry draws nothing.
struct ZMEtelPantryRow: View {
    /// The owner's shelf as the page read it (`FoodClient.pantry()`).
    let rows: [PantryRow]
    let onOpen: () -> Void
    @Environment(\.openMeal) private var openMeal

    private var items: [ZMBarcodeTicket.Item] {
        // the scanned ones (they carry a barcode) first, then the rest of the shelf, in the shelf's own order
        let shelf = rows.filter { $0.onShelf && $0.id != nil }
        let ordered = shelf.filter { ($0.barcode ?? "").isEmpty == false } + shelf.filter { ($0.barcode ?? "").isEmpty }
        return ordered.prefix(12).map { r in
            ZMBarcodeTicket.Item(id: r.rowKey, title: r.name, detail: Self.detail(r), barcode: r.barcode, glyph: .etel)
        }
    }

    private static func detail(_ r: PantryRow) -> String {
        var parts: [String] = []
        if let b = r.brand, !b.isEmpty { parts.append(b) }
        if let k = r.kcal { parts.append("\(Int(k.rounded())) kcal / \(shelfBasis(r))") }
        return parts.isEmpty ? "Kamra" : parts.joined(separator: " · ")
    }

    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center) { head; Spacer(minLength: 8); scan }
                    VStack(alignment: .leading, spacing: 2) { head; scan }
                }
                ZMTicketRow(items, hint: "Megnyitja a keresést, ahol a Kamra is van") { _ in onOpen() }
            }
        }
    }

    private var head: some View {
        Text("Kamra és beolvasott").font(.headline.weight(.semibold)).zmInk(.primary)
            .accessibilityAddTraits(.isHeader).padding(.top, 8)
    }

    private var scan: some View {
        ZMButton("Vonalkód", glyph: .barcode, kind: .quiet) { openMeal(MealStart(entrance: .barcode)) }
            .accessibilityHint("Megnyitja a vonalkód-beolvasót")
    }
}
