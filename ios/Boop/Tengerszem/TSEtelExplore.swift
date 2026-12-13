import SwiftUI
import BoopCore
import BoopDesign

// The explore and deep-dive sections of the Étel face (`TSEtelFace.swift`, mezo-r36n9.432): Makrók, Célok, Minőség +
// Vércukorhatás with the glucose ridge, the quality factors and the doors. Pure views of the day and the host's routes.

// MARK: - Makrók: the energy split, then each macro against its target (g or %)

struct TSEtelMacros: View {
    let model: KVModel
    @Binding var grams: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    private struct Macro: Identifiable {
        let id: String
        let name: String
        let value: Double
        let goal: Double
        let kcalPer: Double
        let color: Color
    }

    /// The old page's order: Zsír · Szénhidrát · Fehérje; the reference's soft pastels: fat sky, carbs sand, protein blush.
    private var macros: [Macro] {
        [Macro(id: "fat", name: "Zsír", value: model.fat, goal: model.fatGoal, kcalPer: 9, color: TS.sky),
         Macro(id: "carbs", name: "Szénhidrát", value: model.carbs, goal: model.carbsGoal, kcalPer: 4, color: TS.sand),
         Macro(id: "protein", name: "Fehérje", value: model.protein, goal: model.proteinGoal, kcalPer: 4, color: TS.blush)]
    }

    private var total: Double { model.fat * 9 + model.carbs * 4 + model.protein * 4 }

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                                                  : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
        TSPanel("Makrók") {
            VStack(alignment: .leading, spacing: 14) {
                TSSegment([(true, "Gramm"), (false, "Százalék")], selected: grams) { grams = $0 }
                if total > 0 {
                    TSSplit(macros.map { TSSplit.Part(id: $0.id, value: $0.value * $0.kcalPer, color: $0.color) })
                }
                layout {
                    ForEach(macros) { column($0) }
                }
            }
        }
    }

    private func share(_ m: Macro) -> Int { Int((m.value * m.kcalPer / max(total, 1) * 100).rounded()) }

    private func column(_ m: Macro) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Capsule().fill(m.color).frame(width: 12, height: 5)
                Text(verbatim: m.name).font(TSType.labelStrong).foregroundStyle(TS.ink).lineLimit(1).minimumScaleFactor(0.8)
            }
            Text(verbatim: grams ? "\(Int(m.value)) g" : "\(share(m)) %").font(TSType.numberS).foregroundStyle(TS.ink)
                .contentTransition(.numericText())
            TSLevel(m.goal > 0 ? m.value / m.goal : 0, tint: m.color, height: 6)
            Text(verbatim: "cél \(Int(m.goal)) g").font(TSType.small).foregroundStyle(TS.ink2)
        }
        .tsEtelInner()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(m.name): \(Int(m.value)) gramm, a cél \(Int(m.goal)) gramm"
                            + (total > 0 ? ", a mai energia \(share(m)) százaléka" : ""))
    }
}

// MARK: - Célok: the three Kaja goal groups; the card opens every goal and its setting

struct TSEtelGoals: View {
    let model: KVModel
    let onOpen: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let (met, of) = model.goalsMet
        TSPanel("Célok") {
            VStack(alignment: .leading, spacing: 14) {
                TSBadge("\(met) / \(of) teljesült", tint: TS.sageText)
                group("Energia és makrók", model.goalsEnergy)
                group("Érd el", Array(model.goalsTarget.prefix(3)), more: model.goalsTarget.count - 3)
                group("Ne lépd túl", model.goalsLimit)
                TSButton("Minden cél és a beállításuk", kind: .secondary, action: onOpen)
                    .accessibilityHint("Megnyitja az összes célt")
            }
        }
    }

    @ViewBuilder private func group(_ title: String, _ goals: [KVGoal], more: Int = 0) -> some View {
        if !goals.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title).tsEyebrow(TS.ink2)
                    Spacer(minLength: 8)
                    if more > 0 { Text(verbatim: "+\(more) további cél").font(TSType.small).foregroundStyle(TS.ink2) }
                }
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(goals) { row($0) }
                }
                .tsEtelInner()
            }
        }
    }

    private func row(_ g: KVGoal) -> some View {
        let over = g.kind == .limit && (g.value ?? 0) > g.goal
        let fraction = g.goal > 0 ? min((g.value ?? 0) / g.goal, 1) : 0
        let tint: Color = g.kind == .limit ? (over ? TS.blush : TS.stoneLight) : TS.sage
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                                  : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        return VStack(alignment: .leading, spacing: 6) {
            layout {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(verbatim: g.name).font(TSType.label).foregroundStyle(TS.ink)
                    if g.own { TSBadge("saját cél", tint: TS.sageText) }
                }
                if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
                if let v = g.value {
                    Text(verbatim: "\(Self.number(v)) / \(Self.number(g.goal)) \(g.unit)").font(TSType.small).monospacedDigit()
                        .foregroundStyle(over ? TS.blushText : TS.ink2)
                } else {
                    Text("nincs adat").font(TSType.small).foregroundStyle(TS.ink2)
                }
            }
            TSLevel(g.value == nil ? 0 : fraction, tint: tint, mark: g.kind == .limit ? 1 : nil, height: 6)
        }
        .accessibilityElement(children: .combine)
    }

    /// The old goal bar's numbers: one decimal (comma) below 10, else whole.
    static func number(_ v: Double) -> String {
        v < 10 && v != floor(v) ? String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") : String(Int(v.rounded()))
    }
}

// MARK: - Minőség + Vércukorhatás, and the estimated glucose day curve

struct TSEtelQuality: View {
    let model: KVModel
    let onMeal: (UUID) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                                                  : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
        TSPanel("Minőség és vércukorhatás") {
            VStack(alignment: .leading, spacing: 12) {
                layout {
                    stat("Minőség", value: model.locked ? nil : model.qualityWord.map(kajaSentence),
                         note: "\(model.factors.filter { $0.points > 0 }.count) pozitív tényező",
                         level: model.qualityFraction)
                    stat("Vércukorhatás", value: model.locked ? nil : model.glucoseWord.map(kajaSentence),
                         note: model.spikes == 0 ? "nem volt nagy kiugrás" : "\(model.spikes) várható kiugrás",
                         level: max(0.05, 1 - Double(model.spikes) / 3))
                }
                if !model.meals.isEmpty {
                    TSEtelGlucoseRidge(model: model, onMeal: onMeal).tsEtelInner()
                }
            }
        }
    }

    private func stat(_ title: String, value: String?, note: String, level: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).tsEyebrow(TS.ink2)
            if let value {
                Text(verbatim: value).font(TSType.numberS).foregroundStyle(TS.ink).lineLimit(2).minimumScaleFactor(0.8)
                TSLevel(level, tint: TS.sage, height: 6)
                Text(verbatim: note).font(TSType.small).foregroundStyle(TS.ink2)
            } else {
                Text(verbatim: "–").font(TSType.numberS).foregroundStyle(TS.ink2)
                    .accessibilityLabel("nincs érték")
                Text(model.locked ? "zárva" : "nincs adat").font(TSType.small).foregroundStyle(TS.ink2)
            }
        }
        .tsEtelInner()
        .accessibilityElement(children: .combine)
    }
}

/// The day's estimated glucose response as a ridge (BoopCore `glucoseDayCurve`, as the old card), 06:00–23:00 with
/// the line ending at now today; each meal a marker on the shore that opens it.
struct TSEtelGlucoseRidge: View {
    let model: KVModel
    let onMeal: (UUID) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    private static let from = 6.0, to = 23.0, step = 0.05

    private var values: [Double?] {
        let end = max(Self.from, min(model.nowHour ?? Self.to, Self.to))
        let run = glucoseDayCurve(meals: model.meals.map { (at: $0.hour, band: $0.glucose) }, from: Self.from, to: end,
                                  step: Self.step)
        let count = Int(((Self.to - Self.from) / Self.step).rounded()) + 1
        return run + Array(repeating: nil, count: max(0, count - run.count))
    }

    private func place(_ hour: Double, _ width: CGFloat) -> CGFloat {
        CGFloat((min(max(hour, Self.from), Self.to) - Self.from) / (Self.to - Self.from)) * width
    }

    private func color(_ level: GlucoseLevel?) -> Color {
        switch level {
        case .low: TS.moss
        case .mid: TS.sand
        case .high: TS.rose
        case nil: TS.ink3
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(model.isToday ? "Vércukorhatás ma" : "Vércukorhatás aznap").font(TSType.labelStrong)
                    .foregroundStyle(TS.ink)
                TSBadge("becsült", tint: TS.skyText)
                Spacer(minLength: 0)
            }
            ZStack(alignment: .topLeading) {
                TSRidge(values, tint: TS.dusk, range: 0...1.1, height: 120)
                    .accessibilityHidden(true)
                GeometryReader { geo in
                    let w = geo.size.width, h = geo.size.height
                    if let now = model.nowHour, now < Self.to {
                        Rectangle().fill(TS.ink.opacity(0.28)).frame(width: 1, height: h)
                            .position(x: place(now, w), y: h / 2)
                            .accessibilityHidden(true)
                    }
                    ForEach(model.meals) { m in
                        Button { onMeal(m.id) } label: {
                            Circle().fill(color(m.glucose)).frame(width: 12, height: 12)
                                .overlay { Circle().strokeBorder(TS.ground, lineWidth: 2) }
                                .frame(width: TS.touch, height: TS.touch)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TSPressStyle())
                        .accessibilityLabel("\(m.name), \(KVModel.time(m.hour)), vércukorhatás: \(m.glucose?.word ?? "nincs adat")")
                        .accessibilityHint("Megnyitja az étkezést")
                        .position(x: place(m.hour, w), y: h * 0.96)
                    }
                }
            }
            .frame(height: 120)
            GeometryReader { geo in
                ForEach([6, 10, 14, 18, 22], id: \.self) { hr in
                    Text(verbatim: "\(hr):00").font(.caption2).monospacedDigit().foregroundStyle(TS.ink2)
                        .position(x: min(max(place(Double(hr), geo.size.width), 16), geo.size.width - 16), y: 8)
                }
            }
            .frame(height: 16)
            .accessibilityHidden(true)
            legend
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Becsült vércukorhatás a nap során, étkezésenként")
    }

    private var legend: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                                                  : AnyLayout(HStackLayout(spacing: 14))
        return layout {
            key(.low, "szépen simít")
            key(.mid, "szelídebb domb")
            key(.high, "megdobja")
        }
        .accessibilityHidden(true)
    }

    private func key(_ level: GlucoseLevel, _ text: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color(level)).frame(width: 8, height: 8)
            Text(verbatim: text).font(.caption).foregroundStyle(TS.ink2)
        }
    }
}

// MARK: - Minőségi tényezők: every factor, folded inside its own panel

struct TSEtelFactors: View {
    let model: KVModel
    @Binding var open: Bool
    let onFactor: (KVFactor) -> Void
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let all = KVFactor.all(model.factors)
        TSPanel {
            VStack(alignment: .leading, spacing: 12) {
                Button {
                    withAnimation(still ? nil : TSMotion.component) { open.toggle() }
                } label: {
                    HStack(spacing: 8) {
                        Text("Minőségi tényezők").tsPanelTitle()
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(TS.ink3)
                            .rotationEffect(.degrees(open ? 180 : 0))
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: TS.touch)
                    .contentShape(Rectangle())
                }
                .buttonStyle(TSPressStyle(tick: false))
                .accessibilityAddTraits(.isHeader)
                .accessibilityValue(open ? "nyitva" : "csukva")
                .accessibilityHint(open ? "Becsukja a részt" : "Kinyitja a részt")
                if open {
                    VStack(spacing: 8) {
                        ForEach(all) { f in row(f) }
                    }
                    .transition(still ? .opacity : .opacity.combined(with: .offset(y: -8)))
                }
            }
        }
    }

    private func row(_ f: KVFactor) -> some View {
        let shown = f.hasData ? Self.rounded(f.points) : "–"
        return TSRow(icon: tsEtelOutline(f.icon), tint: f.isLimit ? TS.blushText : TS.sageText, title: f.name,
                     sub: f.note, action: { onFactor(f) }) {
            HStack(spacing: 10) {
                TSLevel(f.max > 0 ? min(abs(f.points) / f.max, 1) : 0, tint: f.points < 0 ? TS.blush : TS.sage, height: 6)
                    .frame(width: 44)
                Text(verbatim: shown).font(TSType.labelStrong).monospacedDigit()
                    .foregroundStyle(f.points > 0 ? TS.sageText : (f.points < 0 ? TS.blushText : TS.ink2))
                    .frame(minWidth: 30, alignment: .trailing)
                    .accessibilityLabel(f.hasData ? "\(shown) pont" : "nincs adat")
            }
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tsGlass(in: RoundedRectangle(cornerRadius: TS.rInner, style: .continuous), .inner)
        .accessibilityHint("Megnyitja a tényező részleteit")
    }

    /// The list shows whole points (the factor page keeps the decimal), as the old list.
    static func rounded(_ points: Double) -> String {
        let v = points.rounded()
        return v > 0 ? "+\(Int(v))" : (v < 0 ? "−\(Int(abs(v)))" : "0")
    }
}

// MARK: - Tovább: the doors

struct TSEtelDoors: View {
    let menu: EvadMenuStore?
    let onSearch: () -> Void
    let onWeek: (KajaRoot.Week) -> Void

    var body: some View {
        TSPanel("Tovább") {
            VStack(spacing: 8) {
                door(TSRow(icon: "magnifyingglass", title: "Receptek · Ételek · Kamra", sub: "Keress, és egy érintéssel rögzítsd",
                           action: onSearch))
                    .accessibilityHint("Megnyitja a kereső oldalt")
                if let menu {
                    door(TSRow(icon: "calendar", title: "Heti menü", sub: Self.menuLine(menu), action: { onWeek(.menu) }))
                        .accessibilityHint("Megnyitja a heti menüt")
                    if let l = menu.list {
                        let live = l.items.filter { !$0.removed }
                        door(TSRow(icon: "cart", title: "Bevásárlólista",
                                   sub: live.isEmpty ? "Még üres" : "\(live.count(where: \.checked)) / \(live.count) a kosárban",
                                   action: { onWeek(.list) }))
                            .accessibilityHint("Megnyitja a bevásárlólistát")
                    }
                }
            }
        }
    }

    private func door(_ row: some View) -> some View {
        row.padding(.horizontal, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .tsGlass(in: RoundedRectangle(cornerRadius: TS.rInner, style: .continuous), .inner)
    }

    /// The old week card's line for the menu's state.
    static func menuLine(_ menu: EvadMenuStore) -> String {
        guard let w = menu.week else { return menu.menuProblem == nil ? "Töltöm" : "Most nem tudom betölteni" }
        let when = menu.showsNextWeek ? "Jövő hét" : "E hét"
        return switch w.status {
        case "seeding": "Válaszd ki a recepteket hozzá"
        case "none": when + " · még nincs menü"
        case "proposed": when + " · jóváhagyásra vár"
        default: when + " · jóváhagyva"
        }
    }
}

/// A hairline between rows inside nested glass.
struct TSEtelDivider: View {
    var inset: CGFloat = 0
    var body: some View {
        Rectangle().fill(TS.hairline).frame(height: 1).padding(.leading, inset).accessibilityHidden(true)
    }
}

extension View {
    /// Nested glass inside a panel: the reference's lighter field / tile / row.
    func tsEtelInner(_ padding: CGFloat = 12) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .tsGlass(in: RoundedRectangle(cornerRadius: TS.rInner, style: .continuous), .inner)
    }
}
