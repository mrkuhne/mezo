import SwiftUI
import BoopCore
import BoopDesign

// The pages behind the day's three food readings and the factor list (owner, 2026-12-17): each says why its number is
// what it is, from what the server already sent — never a made-up figure. Pushed under the Étel page, so every one
// draws its own way back.

/// The shared frame of a page behind the Étel page: back, its name, the scrolling content on the honey ground.
struct PEtelBackPage<Content: View>: View {
    let title: String
    /// The character's picture beside the page's large title, its feet on the first card.
    var scene: String? = nil
    let onClose: () -> Void
    @ViewBuilder var content: Content

    @Environment(PCChromeState.self) private var chrome: PCChromeState?
    @Environment(\.pcFigureSex) private var sex
    @Environment(\.dynamicTypeSize) private var typeSize
    private var leads: Bool { scene.map { PCFigure.shows($0, sex: sex, typeSize: typeSize) } ?? false }

    var body: some View {
        PCPage(tab: .etel) {
            HStack(spacing: 10) {
                PCRoundButton("chevron.left", label: "Vissza", size: 40, weight: .regular, action: onClose)
                if !leads {
                    Text(title).font(PCFont.group).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.8)
                        .accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: 0)
            }
            .frame(height: 48)
        } content: {
            if leads, let scene { PCPageLead(title, scene: scene) }
            content
        }
        // it opens and closes with the whole bar, whatever the page under it was scrolled to
        .onAppear { chrome?.folded = false }
        .onDisappear { chrome?.folded = false }
    }
}

/// The lead tile of a „why" page: the dial, its word and one sentence.
struct PEtelWhyHead: View {
    let value: Double?
    let hue: PCHue
    /// The lead card's glaze; nil = the dial's hue.
    var tint: PCHue? = nil
    var valueText: String?
    var unit: String?
    let word: String
    let sentence: String
    let name: String
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14)) : AnyLayout(HStackLayout(spacing: 18))
        PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: tint ?? hue, lead: true) {
            layout {
                PCDial(value: value, hue: hue, size: 128, valueText: valueText, unit: unit, accessibilityName: name)
                VStack(alignment: .leading, spacing: 6) {
                    Text(word).font(PCFont.display(24, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                    Text(sentence).font(PCFont.body).foregroundStyle(PC.ink2).lineSpacing(2)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A shelf of factors under a title; each row opens that factor.
struct PEtelFactorShelf: View {
    let title: String
    var icon = "chart.bar.fill"
    let factors: [KVFactor]
    let onFactor: (KVFactor) -> Void
    var body: some View {
        if !factors.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                PCCalmCard(title, icon: icon, hue: .food) {
                    ForEach(Array(factors.enumerated()), id: \.element.id) { i, f in
                        if i > 0 { PCRule(inset: 66) }
                        Button { onFactor(f) } label: { PEtelFactorRow(factor: f) }
                            .buttonStyle(PCPress())
                    }
                }
            }
        }
    }
}

// MARK: - Minőség

/// **Why the quality is what it is**: the share of the 100 „good" points the day earned, what gave them and where the
/// most were left. The penalties are not part of it — they only lower the daily score (server: `KajaContributorEngine`).
struct PEtelQualityPage: View {
    let model: KVModel
    let onClose: () -> Void
    let onFactor: (KVFactor) -> Void

    private var percent: Int? { model.locked || model.qualityWord == nil ? nil : Int((model.qualityFraction * 100).rounded()) }
    private var good: [KVFactor] { model.factors.filter { !$0.isLimit } }
    private var gave: [KVFactor] { good.filter { $0.points >= 0.5 }.sorted { $0.points > $1.points } }
    /// Where the most points were left on the table.
    private var left: [(factor: KVFactor, gap: Int)] {
        good.map { ($0, Int(($0.max - $0.points).rounded())) }.filter { $0.1 >= 1 }.sorted { $0.1 > $1.1 }.prefix(5).map { $0 }
    }
    private var minus: Int { Int(abs(model.factors.filter { $0.points < 0 }.reduce(0) { $0 + $1.points }).rounded()) }

    private var how: String {
        let base = "A jó dolgokért (például rost, fehérje, zöldség, víz) összesen 100 pont jár. A minőség azt mutatja, ebből mennyit szereztél meg. Amihez nincs adat, az kimarad, és a többi súlya nő."
        guard let percent, let score = model.score else { return base }
        if minus == 0 { return base + " Ma semmi nem vont le, ezért a napi pontszámod is ennyi." }
        guard abs(percent - minus - score) <= 1 else { return base + " A levonások itt nem számítanak, azok csak a napi pontszámot csökkentik." }
        return base + " A levonások itt nem számítanak, azok csak a napi pontszámot csökkentik: \(percent) − \(minus) = \(score)."
    }

    var body: some View {
        let reading = PEtelReading(title: "Minőség", scene: "alma", value: percent.map(Double.init), unit: "%", hue: .recovery,
                                   word: model.qualityWord.map(kajaSentence) ?? (model.locked ? "Még zárva" : "Nincs adat"),
                                   sentence: percent.map { "A megszerezhető 100 jó pontból \($0) jött össze." }
                                      ?? "Akkor nyílik meg, ha a napi kalóriacélod 40 %-át már rögzítetted.",
                                   how: how, symbol: "leaf.fill")
        PEtelReadingPage(reading: reading, onClose: onClose) {
            if percent != nil {
                PEtelFactorShelf(title: "Ami adta", icon: "star.fill", factors: gave, onFactor: onFactor)
                if !left.isEmpty {
                    VStack(alignment: .leading, spacing: 14) {
                        PCCalmCard("Itt maradt még pont", icon: "target", hue: .food) {
                            ForEach(Array(left.enumerated()), id: \.element.factor.id) { i, l in
                                if i > 0 { PCRule(inset: 66) }
                                Button { onFactor(l.factor) } label: {
                                    PCShelfRow(symbol: l.factor.icon, hue: .food, title: l.factor.name, opens: true) {
                                        HStack(spacing: 8) {
                                            PCBar(fraction: l.factor.max > 0 ? max(0, l.factor.points) / l.factor.max : 0, hue: .food, height: 6).frame(width: 48)
                                            Text("\(l.gap)").font(PCFont.number(16, .semibold, relativeTo: .subheadline)).foregroundStyle(PCHue.food.text)
                                                .frame(minWidth: 30, alignment: .trailing)
                                        }
                                    }
                                    .accessibilityElement(children: .ignore)
                                    .accessibilityLabel("\(l.factor.name), még \(l.gap) pont maradt benne")
                                    .accessibilityAddTraits(.isButton)
                                }
                                .buttonStyle(PCPress())
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Vércukorhatás

/// **Why the glucose reading is what it is**: how many meals may have spiked, the estimated day and every meal's own
/// effect. An estimate from the food, never a measurement — the page says so.
struct PEtelGlucosePage: View {
    let model: KVModel
    let onClose: () -> Void
    let onMeal: (UUID) -> Void
    let onFactor: (KVFactor) -> Void

    private var known: Bool { !model.locked && model.glucoseWord != nil }
    private var sentence: String {
        guard known else { return model.locked ? "Akkor nyílik meg, ha a napi kalóriacélod 40 %-át már rögzítetted." : "Még nincs étkezés, amiből becsülni lehetne." }
        switch model.spikes {
        case 0: return "Egyik étkezésed sem dobhatta meg nagyon a vércukrodat."
        case 1: return "Egy étkezésed dobhatta meg nagyon a vércukrodat."
        default: return "\(model.spikes) étkezésed dobhatta meg nagyon a vércukrodat."
        }
    }
    private var factor: KVFactor? { model.factors.first { $0.key == "glucose-spike" && $0.points <= -0.5 } }

    var body: some View {
        let reading = PEtelReading(title: "Vércukorhatás", scene: "seta", value: known ? PEtelGlucosePage.ring(model.spikes) : nil,
                                   valueText: "\(model.spikes)", unit: "kiugrás", hue: .sky,
                                   word: known ? kajaSentence(model.glucoseWord ?? "") : (model.locked ? "Még zárva" : "Nincs adat"),
                                   sentence: sentence, how: Self.how, symbol: "drop.fill")
        PEtelReadingPage(reading: reading, onClose: onClose) {
            if !model.meals.isEmpty {
                VStack(alignment: .leading, spacing: 14) {
                    PCGroupHead("Így telt a nap", line: "Becslés az ételeidből, nem mérés.")
                    PEtelGlucoseWell(model: model, onMeal: onMeal)
                }
                VStack(alignment: .leading, spacing: 14) {
                    PCCalmCard("Étkezésenként", icon: "fork.knife", hue: .food) {
                        ForEach(Array(model.meals.enumerated()), id: \.element.id) { i, m in
                            if i > 0 { PCRule(inset: 18) }
                            Button { onMeal(m.id) } label: { row(m) }.buttonStyle(PCPress())
                        }
                    }
                }
            }
            if let factor { PEtelFactorShelf(title: "Ennyit vont le a napból", factors: [factor], onFactor: onFactor) }
        }
    }

    static let how = "Ez becslés az ételeidből, nem mérés. A szénhidrát emeli, a cukor még jobban; a rost, a fehérje és a zsír fékezi. Ahol az emelő oldal sokkal erősebb, ott kiugrást jelzünk."

    /// The ring is full on a calm day and empties with every spike.
    static func ring(_ spikes: Int) -> Double { max(5, (1 - Double(spikes) / 3) * 100) }

    private func row(_ m: KVMeal) -> some View {
        let (word, hue): (String, PCHue) = switch m.glucose {
        case .low: ("szépen simít", .recovery)
        case .mid: ("szelídebb domb", .food)
        case .high: ("megdobja", .load)
        case nil: ("nincs adat", .neutral)
        }
        return PCShelfRow(title: m.name, line: "\(KVModel.time(m.hour)) · \(m.c) g szénhidrát", opens: true) {
            PCStatusPill(word, hue: hue)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(m.name), \(KVModel.time(m.hour)), \(word), \(m.c) gramm szénhidrát, \(m.p) gramm fehérje")
        .accessibilityHint("Megnyitja az étkezést")
        .accessibilityAddTraits(.isButton)
    }
}

/// The estimated glucose day with its colour key (the Étel page and the page behind the reading share it).
struct PEtelGlucoseWell: View {
    let model: KVModel
    let onMeal: (UUID) -> Void
    var body: some View {
        PCWell(padding: 14, radius: PC.tileRadius, tint: .sky) {
            VStack(alignment: .leading, spacing: 12) {
                PEtelGlucoseCurve(meals: model.meals, from: 6, to: 23, now: model.nowHour ?? 23, onMeal: onMeal)
                    .frame(height: 132)
                HStack(spacing: 14) {
                    legend(PC.recovery, "szépen simít")
                    legend(PC.carbs, "szelídebb domb")
                    legend(PC.load, "megdobja")
                }
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            }
        }
    }

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(c).frame(width: 8, height: 8)
            Text(t).font(.system(.caption2, design: .rounded)).foregroundStyle(PC.ink2).lineLimit(1).minimumScaleFactor(0.8)
        }
    }
}

// MARK: - All quality factors

/// Every factor the day is judged by, grouped by what it did; the Étel page shows only the two that gave and the two that took the most.
struct PEtelFactorsPage: View {
    let model: KVModel
    let onClose: () -> Void
    let onFactor: (KVFactor) -> Void

    var body: some View {
        let all = KVFactor.all(model.factors)
        PEtelBackPage(title: "Minőségi tényezők", scene: "recept", onClose: onClose) {
            PEtelFactorShelf(title: "Ami adott", icon: "star.fill", factors: all.filter { $0.hasData && $0.points > 0 }, onFactor: onFactor)
            PEtelFactorShelf(title: "Ami levont", factors: all.filter { $0.hasData && $0.points < 0 }, onFactor: onFactor)
            PEtelFactorShelf(title: "Nem mozdított", icon: "scalemass.fill", factors: all.filter { $0.hasData && $0.points == 0 }, onFactor: onFactor)
            PEtelFactorShelf(title: "Még nincs adat", icon: "clock.fill", factors: all.filter { !$0.hasData }, onFactor: onFactor)
        }
    }
}
