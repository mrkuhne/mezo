import SwiftUI
import BoopCore
import BoopDesign

// The top of Étel in Atlas · Zúzmara, after the Codex mockup (mezo-r36n9.439): the energy ring with the three macro
// arcs, Minőség (with the day's food score) · Vércukorhatás (the day's estimated curve), and today's meals as a bare
// swipeable row of drawn dishes.

// MARK: - the hero: energy and macros

/// The slate hero: a tick ring lit to the energy eaten against the day's budget, three concentric arcs for protein,
/// carbs and fat against their goals, the kcal in the middle; the macros at the right as name · grams · ticks in the
/// arc's own shade. The whole tile opens the score page (as the old score dial did).
struct ZMEtelHero: View {
    let model: KVModel
    var future = false
    let onOpen: () -> Void
    @Environment(\.dynamicTypeSize) private var type

    struct Macro: Identifiable {
        let id: String, name: String, grams: Double, goal: Double, shade: Double
        var fraction: Double { goal > 0 ? min(grams / goal, 1) : 0 }
    }

    private var macros: [Macro] {
        [Macro(id: "p", name: "Fehérje", grams: model.protein, goal: model.proteinGoal, shade: 1),
         Macro(id: "c", name: "Szénhidrát", grams: model.carbs, goal: model.carbsGoal, shade: 0.72),
         Macro(id: "f", name: "Zsír", grams: model.fat, goal: model.fatGoal, shade: 0.5)]
    }

    var body: some View {
        ZMTapTile(.slate, padding: 16, label: a11y, hint: "Megnyitja, miből áll az étel-pontszám", action: onOpen) {
            VStack(alignment: .leading, spacing: 14) {
                if type.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 16) { ring; column }
                } else {
                    HStack(alignment: .center, spacing: 16) { ring; column }
                }
                // the ring says it; a sentence only where the day has no score (closed, nothing logged, ahead)
                if let sentence { ZMVoice(sentence) }
            }
        }
    }

    private var ring: some View {
        ZMEtelMacroRing(eaten: model.eaten, goal: model.kcalGoal, macros: macros)
            .frame(width: 148, height: 148)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private var column: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(macros) { m in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(m.name).font(.subheadline.weight(.medium)).zmInk(.primary).lineLimit(1).minimumScaleFactor(0.75)
                        Spacer(minLength: 4)
                        Text("\(Int(m.grams.rounded())) g").font(.subheadline.weight(.bold)).monospacedDigit().zmInk(.primary)
                            .lineLimit(1)
                    }
                    ZMTicks(m.fraction, count: 20, tint: ZM.onSlate.opacity(m.shade))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var sentence: String? {
        if future, model.meals.isEmpty { return "Ez a nap még előtted van." }
        if model.locked {
            return model.isToday ? "Rögzíts még \(maThousands(model.kcalToUnlock)) kcal-t a mai pontszámhoz." : "Kevés rögzítés ezen a napon."
        }
        if model.score != nil { return nil }
        return model.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzítés."
    }

    private var a11y: String {
        var parts = ["Evett energia \(model.eaten)" + (model.kcalGoal > 0 ? " a \(model.kcalGoal) kilokalóriából" : " kilokalória")]
        if model.kcalGoal > 0 {
            let left = model.kcalGoal - model.eaten
            parts.append(left >= 0 ? "még \(left) fér bele" : "\(-left) a cél fölött")
        }
        for m in macros {
            parts.append("\(m.name) \(Int(m.grams.rounded())) gramm" + (m.goal > 0 ? ", cél \(Int(m.goal))" : ""))
        }
        if model.locked { parts.append("Étel-pontszám zárva") }
        else if let s = model.score { parts.append("Étel-pontszám \(s)\(model.dayWord.map { ", \($0)" } ?? "")") }
        if let sentence { parts.append(sentence) }
        return parts.joined(separator: ". ")
    }
}

/// The ring: 60 ticks lit to the energy eaten (the watch colour past the budget), three arcs inside it, the kcal number.
struct ZMEtelMacroRing: View {
    let eaten: Int
    let goal: Int
    let macros: [ZMEtelHero.Macro]
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false

    private var fraction: Double { goal > 0 ? min(Double(eaten) / Double(goal), 1) : 0 }
    private var over: Bool { goal > 0 && eaten > goal }

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                ZMTickRing(count: 60, fraction: 1).stroke(ZM.onSlate2.opacity(0.35), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
                ZMTickRing(count: 60, fraction: shown ? fraction : 0)
                    .stroke(over ? ZM.watch : ZM.onSlate, style: StrokeStyle(lineWidth: 1.9, lineCap: .round))
                ForEach(Array(macros.enumerated()), id: \.element.id) { i, m in
                    let inset = 15 + CGFloat(i) * 9
                    Circle().inset(by: inset).stroke(ZM.onSlate.opacity(0.14), lineWidth: 5)
                    Circle().inset(by: inset)
                        .trim(from: 0, to: shown ? m.fraction : 0)
                        .stroke(ZM.onSlate.opacity(m.shade), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                VStack(spacing: 1) {
                    Text(maThousands(eaten)).font(.system(size: s * 0.19, weight: .light).monospacedDigit())
                        .foregroundStyle(over ? ZM.watch : ZM.onSlate).lineLimit(1).minimumScaleFactor(0.6)
                        .contentTransition(.numericText())
                    Text(goal > 0 ? "/ \(maThousands(goal)) kcal" : "kcal").font(.system(size: max(9, s * 0.068), weight: .medium))
                        .foregroundStyle(ZM.onSlate2).lineLimit(1).minimumScaleFactor(0.7)
                }
                .padding(.horizontal, s * 0.27)
            }
            .frame(width: s, height: s)
        }
        .accessibilityHidden(true)
        .onAppear { withAnimation(ZMMotion.resolve(ZMMotion.chart, reduce: reduce)) { shown = true } }
        .animation(ZMMotion.resolve(ZMMotion.chart, reduce: reduce), value: fraction)
    }
}

// MARK: - Minőség · Vércukorhatás

struct ZMEtelQualityPair: View {
    let model: KVModel
    let onScore: () -> Void

    var body: some View {
        ZMPair { quality } b: { glucose }
    }

    private var quality: some View {
        ZMTapTile(.topic(.food), padding: 14, label: qualityA11y, hint: "Megnyitja, miből áll az étel-pontszám", action: onScore) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 6) {
                    ZMGlyphView(.etel, size: 15).foregroundStyle(ZMTopic.food.ink)
                    ZMLabel("Minőség")
                    Spacer(minLength: 4)
                    scoreMark
                }
                if let word = model.locked ? nil : model.qualityWord.map(kajaSentence) {
                    Text(word).font(.system(.title2, design: .serif).weight(.medium)).foregroundStyle(ZM.ink)
                        .lineLimit(2).minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    ZMTicks(model.qualityFraction, count: 22)
                } else {
                    Text("–").font(.system(.title2, design: .serif)).foregroundStyle(ZM.ink3)
                    Spacer(minLength: 0)
                }
            }
        }
    }

    /// The day's food score as a small ring coin (its ring = the score out of 100); a lock dash while closed.
    @ViewBuilder private var scoreMark: some View {
        let s = model.locked ? nil : model.score
        ZMCoin(s.map(String.init) ?? "–", progress: s.map { Double($0) / 100 }, size: 38,
               ring: s.map { $0 >= 65 ? ZM.good : ($0 >= 45 ? ZMTopic.food.ink : ZM.watch) })
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .padding(.top, -4).padding(.trailing, -4)
    }

    private var qualityA11y: String {
        var t = "Minőség: " + (model.locked ? "zárva" : (model.qualityWord ?? "nincs adat"))
        if !model.locked, let s = model.score { t += ". Étel-pontszám \(s)" }
        let pos = model.factors.filter { $0.points > 0 }.count
        if !model.locked, model.qualityWord != nil { t += ". \(pos) pozitív tényező" }
        return t
    }

    private var glucose: some View {
        ZMTile(ZMLook.classic ? .tinted : .milk, padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    ZMGlyphView(.wave, size: 15).foregroundStyle(ZMTopic.food.ink)
                    ZMLabel("Vércukorhatás")
                }
                if let word = model.locked ? nil : model.glucoseWord.map(kajaSentence) {
                    Text(word).font(.system(.title2, design: .serif).weight(.medium)).foregroundStyle(ZM.ink)
                        .lineLimit(2).minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    if !model.meals.isEmpty { ZMEtelGlucoseMini(model: model).frame(height: 30) }
                } else {
                    Text("–").font(.system(.title2, design: .serif)).foregroundStyle(ZM.ink3)
                    Spacer(minLength: 0)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Vércukorhatás: " + (model.locked ? "zárva" : model.glucoseWord.map {
            "\($0). " + (model.spikes == 0 ? "nem volt nagy kiugrás" : "\(model.spikes) várható kiugrás")
        } ?? "nincs adat"))
    }
}

/// The day's estimated glucose line (the same curve the big Vércukorhatás card draws), small, from 6:00 to now; the
/// watch colour when the day has a spike, green when it stayed smooth.
struct ZMEtelGlucoseMini: View {
    let model: KVModel
    private var values: [Double?] {
        let end = max(6, min(model.nowHour ?? 23, 23))
        return glucoseDayCurve(meals: model.meals.map { (at: $0.hour, band: $0.glucose) }, from: 6, to: end, step: 0.1)
    }
    var body: some View {
        ZMSpark(values, band: nil, tint: model.spikes > 0 ? ZM.watch : ZM.good)
            .accessibilityHidden(true)
    }
}

// MARK: - Étkezések: today's meals as drawn dishes

/// The day's meals as a bare swipeable row (never in a card): each a small card with its drawn dish, time, name and
/// kcal; a tap opens the meal, as the hour grid's cards do.
struct ZMEtelMealRow: View {
    let meals: [KVMeal]
    let onMeal: (UUID) -> Void
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Étkezések").font(.system(.title3, design: .serif).weight(.medium)).zmInk(.primary)
                .accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: ZM.gap) {
                    ForEach(meals) { m in
                        Button { onMeal(m.id) } label: { card(m) }
                            .buttonStyle(ZMPressStyle())
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(KVModel.time(m.hour)), \(m.name), \(m.kcal) kilokalória")
                            .accessibilityHint("Megnyitja az étkezést")
                            .accessibilityAddTraits(.isButton)
                    }
                }
                .scrollTargetLayout()
                .padding(.vertical, 8)
            }
            .scrollClipDisabled()
            .scrollTargetBehavior(.viewAligned)
            .padding(.vertical, -8)
        }
    }

    private var width: CGFloat { type.isAccessibilitySize ? 230 : 146 }

    private func card(_ m: KVMeal) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ZMFoodView(ZMFood.match(m.name, slot: m.slot), size: 72)
                .frame(maxWidth: .infinity)
            Text(KVModel.time(m.hour)).font(.footnote.weight(.medium)).monospacedDigit().foregroundStyle(ZM.ink2)
            Text(m.name).font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink)
                .lineLimit(2, reservesSpace: true).multilineTextAlignment(.leading)
            Text("\(maThousands(m.kcal)) kcal").font(.footnote).monospacedDigit().foregroundStyle(ZM.ink2)
        }
        .padding(12)
        .frame(width: width, alignment: .leading)
        .background { ZMSurface(.milk, radius: ZM.radiusSmall) }
        .contentShape(.rect(cornerRadius: ZM.radiusSmall))
    }
}
