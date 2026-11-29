import SwiftUI
import BoopCore
import BoopDesign

// THROWAWAY SPIKE (mezo-r36n9.227): the retired web app's approved blood-sugar response (glycemicBand.ts +
// GlycemicGlass.tsx, last at a88c6327a^), its rule and copy unchanged. A band only, NEVER a number or an index;
// "magas" is lilac, not an error; an estimated sugar is said out loud; unknown carbs = nothing.

struct GlucoseBand {
    enum Level { case low, mid, high }
    struct Text2 { let title: String, body: String }
    let level: Level
    let sugarEstimated: Bool
    let facts: [(String, String)]
    let tip: Text2
    let steps: [Text2]
    let result: Level?

    private struct Plate { var c, sugar, fiber, p, f: Double
        var index: Double { c * (0.6 + 0.4 * min(1, sugar / max(1, c))) - (fiber * 2 + p * 0.25 + f * 0.2) }
        var level: Level { index < 12 ? .low : index < 24 ? .mid : .high } }

    /// nil only when every line is unknown (a sum of the known ones otherwise), as the web's rollup.
    private static func sum(_ xs: [Double?]) -> Double? { let k = xs.compactMap { $0 }; return k.isEmpty ? nil : k.reduce(0, +) }

    init(meal: BoopCore.Meal) {
        let c = meal.macros.c, known = Self.sum(meal.items.map(\.sugarG))
        let plate = Plate(c: c, sugar: known ?? c * 0.3, fiber: Self.sum(meal.items.map(\.fiberG)) ?? 0, p: meal.macros.p, f: meal.macros.f)
        level = plate.level
        sugarEstimated = known == nil
        facts = [("szénhidrát", "\(Int(c.rounded())) g"), ("ebből cukor", known.map { "\(Int($0.rounded())) g" } ?? "becsült"),
                 ("rost", "\(Int(plate.fiber.rounded())) g"), ("fehérje", "\(Int(plate.p.rounded())) g")]
        let sugary = plate.sugar >= c * 0.45 && plate.sugar >= 12, bare = plate.fiber < 4 && plate.p < 15
        tip = switch plate.level {
        case .low: Text2(title: "Szép egyensúly", body: "A fehérje és a rost lassan engedi fel a vércukrot: ez a tányér magától simít.")
        case .high: sugary ? Text2(title: "Öltöztesd fel a szénhidrátot", body: "Az édes rész magában gyorsan felszívódik. Egy kis fehérje vagy zsír mellé (joghurt, dió) sokat lapít a csúcson.")
                           : Text2(title: "Egy séta most sokat ér", body: "10–15 perc mozgás evés után: az izmok azonnal elhasználják a glükóz egy részét, a csúcs láthatóan kisebb lesz.")
        case .mid: bare ? Text2(title: "Rost előre", body: "Pár falat zöldség vagy saláta a szénhidrát előtt lassítja a felszívódást, a domb így laposabb.")
                        : Text2(title: "Jó irány, egy aprósággal", body: "Ha teheted, a zöldséget és a fehérjét edd előre, a szénhidrátot utoljára: a sorrend önmagában simít a görbén.")
        }
        guard plate.level != .low else { steps = []; result = nil; return }
        var cands: [(Text2, (inout Plate) -> Void)] = []
        if known != nil, plate.sugar >= 10 { cands.append((Text2(title: "Feleannyi édes rész", body: "Az édes összetevőből (méz, lekvár, gyümölcslé, cukros öntet) elég a fele: ez a leggyorsabban felszívódó rész."), { $0.c -= $0.sugar / 2; $0.sugar /= 2 })) }
        if c - plate.sugar >= 40 { cands.append((Text2(title: "Negyeddel kisebb köret", body: "A kenyérből, tésztából, rizsből vagy krumpliból negyeddel kevesebb; a helyére jöhet zöldség."), { $0.c -= ($0.c - $0.sugar) * 0.25 })) }
        cands.append((Text2(title: "Rost mellé", body: "Egy marék zöldség, saláta vagy egy evőkanál chiamag a tányér mellé: a rost fékezi a felszívódást."), { $0.fiber += 5 }))
        if plate.p < 30 { cands.append((Text2(title: "Fehérje mellé", body: "150 g túró, görög joghurt vagy két tojás mellé: a fehérje lassítja a csúcsot."), { $0.p += 18 })) }
        let best = cands.sorted { a, b in var x = plate, y = plate; a.1(&x); b.1(&y); return x.index < y.index }.prefix(2)
        var end = plate; best.forEach { $0.1(&end) }
        steps = best.map(\.0); result = end.level
    }
}

extension GlucoseBand.Level {
    var word: String { switch self { case .low: "alacsony"; case .mid: "közepes"; case .high: "magas" } }
    var headline: String { switch self { case .low: "Szépen simít."; case .mid: "Egy szelídebb domb."; case .high: "Ez most megdobja." } }
    var shape: String { switch self { case .low: "lapos domb"; case .mid: "enyhe emelkedés"; case .high: "csúcs" } }
    var color: Color { switch self { case .low: EtelPalette.main; case .mid: EtelPalette.honey; case .high: Color(red: 0.73, green: 0.65, blue: 0.96) } }
    var peak: CGPoint { switch self { case .low: .init(x: 128, y: 60); case .mid: .init(x: 116, y: 40); case .high: .init(x: 90, y: 12) } }
    var expect: [(String, String, String)] { switch self {
        case .low: [("bolt-sun", "Energia", "Egyenletes energia 3–4 órára"), ("clock-ink", "Alapszint", "Kb. 2 óra múlva ér vissza az alapszintre, finoman"), ("plate-deep", "Éhség", "Az éhség későn, fokozatosan tér vissza")]
        case .mid: [("bolt-sun", "Energia", "Stabil energia 2–3 órára"), ("clock-ink", "Alapszint", "Kb. 2 óra múlva újra alapszinten"), ("plate-deep", "Éhség", "Az éhség 2–3 óra múlva jelentkezik")]
        case .high: [("bolt-sun", "Energia", "Gyors löket, majd visszaesés"), ("clock-ink", "Alapszint", "Kb. 1,5 óra múlva zuhan, az alapszint alá is eshet"), ("plate-deep", "Éhség", "A visszaesés után korán, akár 1–1,5 óra múlva újra megéhezhetsz")]
    } }
}

/// The expected shape over three hours (the web's own 240 × 110 paths): no value axis, only time.
struct GlucoseCurve: View {
    let level: GlucoseBand.Level
    private func path(_ s: CGSize, closed: Bool) -> Path {
        func q(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x / 240 * s.width, y: y / 110 * s.height) }
        return Path { p in
            p.move(to: q(8, 78))
            switch level {
            case .low: p.addCurve(to: q(128, 60), control1: q(56, 76), control2: q(92, 62)); p.addCurve(to: q(232, 78), control1: q(166, 60), control2: q(200, 72))
            case .mid: p.addCurve(to: q(116, 40), control1: q(50, 76), control2: q(76, 42)); p.addCurve(to: q(232, 78), control1: q(158, 40), control2: q(190, 68))
            case .high: p.addCurve(to: q(90, 12), control1: q(46, 76), control2: q(62, 14)); p.addCurve(to: q(142, 82), control1: q(112, 11), control2: q(122, 52)); p.addCurve(to: q(232, 84), control1: q(160, 106), control2: q(208, 90))
            }
            if closed { p.addLine(to: q(232, 78)); p.closeSubpath() }
        }
    }
    var body: some View {
        VStack(spacing: 4) {
            GeometryReader { g in
                path(g.size, closed: true).fill(LinearGradient(colors: [level.color.opacity(0.55), level.color.opacity(0.06)], startPoint: .top, endPoint: .bottom))
                Path { $0.move(to: CGPoint(x: 0, y: g.size.height * 78 / 110)); $0.addLine(to: CGPoint(x: g.size.width, y: g.size.height * 78 / 110)) }
                    .stroke(.white.opacity(0.28), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                path(g.size, closed: false).stroke(level.color, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                Circle().fill(.white).frame(width: 9, height: 9)
                    .position(x: level.peak.x / 240 * g.size.width, y: level.peak.y / 110 * g.size.height)
            }
            HStack { Text("evés"); Spacer(); Text("+1 ó"); Spacer(); Text("+2 ó"); Spacer(); Text("+3 ó") }
                .nkFont(10.5).foregroundStyle(.white.opacity(0.45))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A várható vércukor-válasz alakja három órán át: \(level.shape)")
    }
}

/// The page's third evaluation card: the picture and the band's word; a tap opens the explanation.
struct GlucoseCard: View {
    let band: GlucoseBand
    let open: () -> Void
    var body: some View {
        Button(action: open) {
            EtelSheetCard(label: "VÉRCUKOR-VÁLASZ") {
                HStack {
                    Text(band.level.word).nkFont(22, design: .serif).foregroundStyle(band.level.color)
                    Spacer()
                    Image(systemName: "chevron.right").nkFont(13, .semibold).foregroundStyle(.white.opacity(0.4))
                }
                GlucoseCurve(level: band.level).frame(height: 104)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Vércukor-válasz: \(band.level.word)")
        .accessibilityHint("Megnyitja a részletes magyarázatot")
    }
}

struct GlucoseDetail: View {
    let band: GlucoseBand
    /// nil = not written yet (the computed swaps stand in), empty = nothing to smooth.
    let aiTips: [GlucoseTip]?
    let close: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    NKMono("VÉRCUKOR-VÁLASZ · VÁRHATÓ HATÁS")
                    Text(band.level.word.prefix(1).uppercased() + band.level.word.dropFirst()).nkFont(32, design: .serif).foregroundStyle(band.level.color)
                    Text(band.level.headline).nkFont(16, .medium).foregroundStyle(.white.opacity(0.9))
                }
                GlucoseCurve(level: band.level).frame(height: 160)
                NKFlowRow(spacing: 6, rowSpacing: 6) { ForEach(band.facts, id: \.0) { EtelPill(text: "\($0.0) \($0.1)") } }
                if band.sugarEstimated {
                    small("A cukor mennyiségét nem tudjuk: a szénhidrát 30%-át vettük finomítottnak. Ez becslés, nem mért adat; a sáv ezért is sáv, nem szám.")
                }
                section("MIT ÉRZEL MAJD") {
                    ForEach(band.level.expect, id: \.1) { row($0.0, $0.1, $0.2) }
                    small("Minél laposabb a domb, annál egyenletesebb az energiád; a magas, hegyes csúcs gyors visszaesést és korai éhséget hoz.")
                }
                section("MOST") { row("leaf-sage", band.tip.title, band.tip.body) }
                if band.level != .low, let ai = aiTips, !ai.isEmpty {
                    section("LEGKÖZELEBB ÍGY LESZ LAPOSABB") {
                        ForEach(Array(ai.enumerated()), id: \.offset) { row("spark-cream", "\($0.offset + 1). \($0.element.title)", $0.element.body) }
                        small("Javaslat a tányérod tételeiből.")
                    }
                } else if aiTips == nil, let result = band.result {
                    section("LEGKÖZELEBB ÍGY LESZ LAPOSABB") {
                        ForEach(Array(band.steps.enumerated()), id: \.offset) { row("spark-cream", "\($0.offset + 1). \($0.element.title)", $0.element.body) }
                        small(result == band.level ? "A kettővel együtt laposabb lesz a domb, de még a \(band.level.word) sávban marad."
                                                   : "A kettővel együtt: \(result.word) vércukor-válasz.")
                    }
                }
                small("Becslés az étkezés összetételéből, nem mérés és nem orvosi előrejelzés. Sávot mutatunk, számot nem: egy vegyes tányér pontos vércukor-csúcsát senki nem tudja kiszámolni.")
                Button(action: close) {
                    Text("Kész").nkFont(15, .semibold).foregroundStyle(NK.ground)
                        .frame(maxWidth: .infinity, minHeight: 48).background(Capsule().fill(.white.opacity(0.95)))
                }
                .buttonStyle(.plain)
            }
            .padding(22).padding(.top, 8).padding(.bottom, 20)
        }
        .scrollIndicators(.hidden)
        .background(LinearGradient(colors: [band.level.color.opacity(0.2), .clear], startPoint: .top, endPoint: .center).ignoresSafeArea())
        .presentationDetents([.fraction(0.85)])
        .presentationBackground(NK.ground)
        .presentationCornerRadius(34)
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }

    private func section(_ label: String, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) { NKMono(label); content() }
    }
    private func small(_ t: String) -> some View {
        Text(t).nkFont(12.5).lineSpacing(2).foregroundStyle(.white.opacity(0.5)).fixedSize(horizontal: false, vertical: true)
    }
    private func row(_ glyph: String, _ title: String, _ body: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack { Circle().fill(band.level.color.opacity(0.16)).frame(width: 30, height: 30); NKGlyph(glyph, band.level.color, size: 15) }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).nkFont(14.5, .medium).foregroundStyle(.white.opacity(0.95))
                Text(body).nkFont(14).lineSpacing(2).foregroundStyle(.white.opacity(0.75))
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
