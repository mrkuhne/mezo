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
        let kind: TSMacro
    }

    /// The old page's order: Zsír · Szénhidrát · Fehérje; the reference's soft pastels: fat sky, carbs sand, protein blush.
    private var macros: [Macro] {
        [Macro(id: "fat", name: "Zsír", value: model.fat, goal: model.fatGoal, kcalPer: 9, color: TS.sky, kind: .fat),
         Macro(id: "carbs", name: "Szénhidrát", value: model.carbs, goal: model.carbsGoal, kcalPer: 4, color: TS.sand, kind: .carbs),
         Macro(id: "protein", name: "Fehérje", value: model.protein, goal: model.proteinGoal, kcalPer: 4, color: TS.blush, kind: .protein)]
    }

    private var total: Double { model.fat * 9 + model.carbs * 4 + model.protein * 4 }

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                                                  : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
        TSPanel {
            VStack(alignment: .leading, spacing: TS.stack) {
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
            Image(systemName: m.kind.symbol).font(.subheadline.weight(.regular)).foregroundStyle(m.kind.tint)
                .frame(width: 20, alignment: .center)
            Text(verbatim: grams ? "\(Int(m.value)) g" : "\(share(m)) %").font(TSType.numberS).foregroundStyle(TS.ink)
                .contentTransition(.numericText())
            TSLevel(m.goal > 0 ? m.value / m.goal : 0, tint: m.color, height: 6)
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
        TSPanel {
            VStack(alignment: .leading, spacing: TS.stack) {
                HStack(alignment: .center, spacing: 12) {
                    TSIconValue("checkmark.circle", "\(met) / \(of)", tint: TS.sageText, label: "Teljesült célok")
                    Spacer(minLength: 8)
                    TSRoundButton("chevron.right", label: "Minden cél", kind: .glass, size: 44, action: onOpen)
                        .accessibilityHint("Megnyitja az összes célt")
                }
                group(model.goalsEnergy, lead: "Energia")
                group(Array(model.goalsTarget.prefix(3)), lead: "Érd el", more: model.goalsTarget.count - 3)
                group(model.goalsLimit, lead: "Ne lépd túl")
            }
        }
    }

    /// A group of goal rows, no visible label: the bars carry the meaning (reach fills toward green, limit toward red).
    /// `lead` is only spoken by VoiceOver.
    @ViewBuilder private func group(_ goals: [KVGoal], lead: String, more: Int = 0) -> some View {
        if !goals.isEmpty {
            VStack(alignment: .leading, spacing: TS.stack) {
                ForEach(goals) { row($0, lead: lead) }
                if more > 0 {
                    // The overflow count sits at the group's trailing inset, inside the card (never on a row of its own outside it).
                    Text(verbatim: "+\(more)").font(TSType.small).foregroundStyle(TS.ink2)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .accessibilityLabel("további \(more) cél")
                }
            }
            .tsEtelInner()
        }
    }

    private func row(_ g: KVGoal, lead: String) -> some View {
        let kind: TSGoalBar.Kind = g.kind == .limit ? .limit : .reach
        let progress: Double? = g.value.map { g.goal > 0 ? $0 / g.goal : 0 }
        let valueTint = TSGoalBar.tint(progress, kind)
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                                  : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        return VStack(alignment: .leading, spacing: 6) {
            layout {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    // One icon column on every row: the „own goal" mark or an empty slot, so names align across rows.
                    Group {
                        if g.own {
                            Image(systemName: "person.crop.circle").font(.footnote).foregroundStyle(TS.sageText)
                        } else {
                            Color.clear
                        }
                    }
                    .frame(width: 18, height: 14)
                    .accessibilityHidden(true)
                    Text(verbatim: g.name).font(TSType.label).foregroundStyle(TS.ink)
                }
                if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
                if let v = g.value {
                    Text(verbatim: "\(Self.number(v)) / \(Self.number(g.goal)) \(g.unit)").font(TSType.small).monospacedDigit()
                        .foregroundStyle(g.value == nil ? TS.ink2 : valueTint)
                } else {
                    Text("nincs adat").font(TSType.small).foregroundStyle(TS.ink2)
                }
            }
            TSGoalBar(progress: progress, kind: kind)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.spoken(g, lead: lead))
    }

    private static func spoken(_ g: KVGoal, lead: String) -> String {
        let l = lead == "Energia" ? "" : "\(lead): "
        guard let v = g.value else { return "\(l)\(g.name), nincs adat" }
        return "\(l)\(g.name) \(number(v)) a \(number(g.goal)) \(g.unit)" + (g.own ? ", saját cél" : "")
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
        TSPanel {
            VStack(alignment: .leading, spacing: TS.stack) {
                layout {
                    stat("leaf", "Minőség", value: model.locked ? nil : model.qualityWord.map(kajaSentence),
                         note: "\(model.factors.filter { $0.points > 0 }.count) pozitív tényező",
                         level: model.qualityFraction)
                    stat("waveform.path.ecg", "Vércukorhatás", value: model.locked ? nil : model.glucoseWord.map(kajaSentence),
                         note: model.spikes == 0 ? "nem volt nagy kiugrás" : "\(model.spikes) várható kiugrás",
                         level: max(0.05, 1 - Double(model.spikes) / 3))
                }
                if !model.meals.isEmpty {
                    TSEtelGlucoseRidge(model: model, onMeal: onMeal).tsEtelInner()
                }
            }
        }
    }

    /// One gauge with the topic's icon inside; the word and note move into the VoiceOver label.
    private func stat(_ symbol: String, _ title: String, value: String?, note: String, level: Double) -> some View {
        TSGauge(value: value == nil ? nil : level * 100, tint: TS.sage, size: 64) {
            Image(systemName: model.locked ? "lock" : symbol).font(.title3).foregroundStyle(value == nil ? TS.ink2 : TS.sageText)
        }
        .tsEtelInner()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(value.map { "\(title): \($0), \(note)" } ?? "\(title): \(model.locked ? "zárva" : "nincs adat")")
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
        VStack(alignment: .leading, spacing: TS.stack) {
            headRow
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
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Becsült vércukorhatás a nap során, étkezésenként")
    }

    /// The badge leads, the three-key legend is the row's trailing anchor — one row, nothing alone.
    private var headRow: some View {
        let keys = Group {
            key(.low, "minus", "szépen simít")
            key(.mid, "waveform.path", "szelídebb domb")
            key(.high, "bolt", "megdobja")
        }
        return Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 6) {
                    TSBadge("Vércukor · becsült", tint: TS.skyText)
                    keys
                }
            } else {
                HStack(spacing: 14) {
                    TSBadge("Vércukor · becsült", tint: TS.skyText)
                    Spacer(minLength: 8)
                    keys
                }
            }
        }
    }

    private func key(_ level: GlucoseLevel, _ symbol: String, _ text: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color(level)).frame(width: 8, height: 8)
            Image(systemName: symbol).font(.caption2.weight(.semibold)).foregroundStyle(TS.ink2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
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
            VStack(alignment: .leading, spacing: TS.stack) {
                Button {
                    withAnimation(still ? nil : TSMotion.component) { open.toggle() }
                } label: {
                    HStack(spacing: 8) {
                        Text("Minőségi tényezők").tsPanelTitle()
                        Spacer(minLength: 8)
                        Image(systemName: open ? "minus" : "plus").font(.footnote.weight(.semibold)).foregroundStyle(TS.ink3)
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
                    VStack(spacing: TS.stack) {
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
                     sub: nil, action: { onFactor(f) }) {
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
        .accessibilityLabel("\(f.name), \(f.hasData ? "\(shown) pont" : "nincs adat"). \(f.note)")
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
        TSPanel {
            VStack(spacing: TS.stack) {
                door(TSRow(icon: "magnifyingglass", title: "Receptek · Ételek · Kamra", action: onSearch))
                    .accessibilityHint("Megnyitja a kereső oldalt")
                if let menu {
                    door(TSRow(icon: "calendar", title: "Heti menü", sub: Self.menuLine(menu), action: { onWeek(.menu) }))
                        .accessibilityHint("Megnyitja a heti menüt")
                    if let l = menu.list {
                        let live = l.items.filter { !$0.removed }
                        door(TSRow(icon: "cart", title: "Bevásárlólista",
                                   sub: live.isEmpty ? "–" : "\(live.count(where: \.checked)) / \(live.count)",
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
