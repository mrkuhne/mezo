import SwiftUI
import BoopCore
import BoopDesign

// Ma in the page rhythm (mezo-r36n9.342): Boop's message, the Rutin and the Heti tanulás as big scenes.

/// Atlas's message as the reference's photo card (Rosé, mezo-r36n9.429): the mood photograph with the headline in
/// serif and the white „Beszéljük meg” pill on it, the whole message under it on pearl glass, and „Atlas a tegnapodról”
/// as a cocoa capsule row when yesterday's text exists.
struct MaBoopScene: View {
    let title: String
    let text: String
    let time: String?
    var today = true
    /// „Atlas a tegnapodról” (`mezo-r36n9.327`): a quiet row under the scene, only when yesterday's text exists.
    var row: VKBoopCardRow? = nil
    var onRow: () -> Void = {}
    let onOpen: () -> Void

    private var eyebrow: String {
        guard let time else { return "ATLAS" }
        return today ? "ATLAS · ma \(time)" : "ATLAS · \(time)"
    }

    var body: some View {
        RZPhotoCard(photo: .ma, eyebrow: eyebrow, title: title, button: "Beszéljük meg", buttonSymbol: "arrow.right",
                    height: 250, action: onOpen) {
            VStack(alignment: .leading, spacing: 14) {
                Text(text).font(RZType.body).lineSpacing(4).foregroundStyle(RZ.ink2)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Atlas üzenete: \(title). \(text)")
                if let row {
                    RZPillRow(symbol: "moon.stars", medal: .cocoa, title: row.title, detail: row.subtitle, action: onRow)
                        .accessibilityHint(row.hint)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Rutin (owner 2026-12-10: „a rutin izgalmas”; a painted card since 2026-12-11, mezo-r36n9.400)

/// The running Rutin on a pearl pane: the name in serif, the weeks as a road of small coins, the weight curve with its
/// target, and the three pillars as figures on cocoa medals.
struct MaRutinScene: View {
    let overview: EvadOverview
    let tap: () -> Void

    var body: some View {
        let h = overview.head, p = overview.pillars
        Button(action: tap) {
            MaPaintedCard(art: "kaja-ikon-trend", artSize: 110, glow: VK.regen2, ground: { Color.clear }) {
                HStack(spacing: 8) {
                    MaChip(text: "Rutin")
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(RZ.copperText)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Color.vk(.white.opacity(0.05), light: .white.opacity(0.35))))
                        .overlay(Circle().strokeBorder(RZ.copper.opacity(0.35), lineWidth: 1))
                }
                Text(h.title).font(RZType.hero).foregroundStyle(RZ.ink)
                    .fixedSize(horizontal: false, vertical: true)
                weeks(h.week, h.weeks)
                weightCurve
                HStack(alignment: .top, spacing: 0) {
                    figure(p.food.trainDayKcal.map { maThousands($0) } ?? "–", "kcal", spoken: "kcal edzésnapon", art: "flame")
                    figure(p.sleep.needMin.map { "\($0 / 60) ó \($0 % 60) p" } ?? "–", p.sleep.bedtime ?? "", spoken: p.sleep.bedtime.map { "alvás, lefekvés \($0)" } ?? "alvás", art: "bed.double")
                    figure("\(p.block.gymDays.count)×", "", spoken: "edzés a héten", art: "dumbbell")
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(RZPress(scale: 0.985))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Megnyitja a Rutint")
    }

    /// The weeks as a road of coins: done weeks struck in quiet copper, this week in metal with its number, the rest a well.
    private func weeks(_ w: Int, _ n: Int) -> some View {
        HStack(spacing: 5) {
            ForEach(1...max(n, 1), id: \.self) { i in
                Circle().fill(i < w ? AnyShapeStyle(RZ.copper.opacity(0.5)) : (i == w ? AnyShapeStyle(RZ.metal) : AnyShapeStyle(RZ.well)))
                    .overlay(Circle().strokeBorder(i <= w ? RZ.glassRim : RZ.hairline, lineWidth: 0.8))
                    .overlay { if i == w { Text("\(i)").font(.system(size: 10, weight: .bold, design: .serif)).foregroundStyle(RZ.onMetal).minimumScaleFactor(0.5) } }
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: i == w ? 28 : 20)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityLabel("\(w). hét a \(n)-ből")
    }

    @ViewBuilder private var weightCurve: some View {
        let wt = overview.weight
        let pts = (wt.series + wt.projection).map(\.kg)
        if pts.count > 1 {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(wt.trendKg.map { String(format: "%.1f", $0).replacingOccurrences(of: ".", with: ",") } ?? "–")
                        .font(RZType.number(44)).monospacedDigit().foregroundStyle(RZ.ink)
                    Text("kg").rzLabel(RZ.copperText)
                    Spacer()
                    if let t = wt.targetKg {
                        // the dashed level in the curve is the goal; here only its number, with a flag
                        Label(String(format: "%.1f", t).replacingOccurrences(of: ".", with: ","), systemImage: "flag.checkered")
                            .font(RZType.display(15, .semibold, relativeTo: .subheadline)).foregroundStyle(RZ.copperText)
                            .accessibilityLabel("cél \(String(format: "%.1f", t).replacingOccurrences(of: ".", with: ",")) kilogramm")
                    }
                }
                MaWeightSpark(series: wt.series.map(\.kg), projection: wt.projection.map(\.kg), target: wt.targetKg)
                    .frame(height: 70)
            }
        }
    }

    private func figure(_ value: String, _ label: String, spoken: String, art: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            RZMedal(art, size: 36, style: .cocoa)
            Text(value).font(RZType.number(22)).monospacedDigit().foregroundStyle(RZ.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
            if !label.isEmpty { Text(label).font(.caption).foregroundStyle(RZ.ink2).lineLimit(1) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(value) \(spoken)")
    }
}

/// The weight line: what was (solid), what Boop expects (dashed), the target (a faint level).
struct MaWeightSpark: View {
    let series: [Double]
    let projection: [Double]
    let target: Double?

    var body: some View {
        GeometryReader { g in
            let all = series + projection + (target.map { [$0] } ?? [])
            let lo = (all.min() ?? 0) - 0.3, hi = (all.max() ?? 1) + 0.3
            let n = max(series.count + projection.count - 1, 1)
            let x = { (i: Int) in g.size.width * CGFloat(i) / CGFloat(n) }
            let y = { (v: Double) in g.size.height * CGFloat(1 - (v - lo) / max(hi - lo, 0.1)) }
            ZStack {
                if let target {
                    Path { p in p.move(to: CGPoint(x: 0, y: y(target))); p.addLine(to: CGPoint(x: g.size.width, y: y(target))) }
                        .stroke(RZ.copper.opacity(0.55), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                }
                Path { p in for (i, v) in series.enumerated() { i == 0 ? p.move(to: CGPoint(x: x(i), y: y(v))) : p.addLine(to: CGPoint(x: x(i), y: y(v))) } }
                    .stroke(RZ.ink, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                if let last = series.last, !projection.isEmpty {
                    Path { p in
                        p.move(to: CGPoint(x: x(series.count - 1), y: y(last)))
                        for (k, v) in projection.enumerated() { p.addLine(to: CGPoint(x: x(series.count + k), y: y(v))) }
                    }
                    .stroke(RZ.copper, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 5]))
                    Circle().fill(RZ.copperText).frame(width: 9, height: 9).position(x: x(series.count - 1), y: y(last))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Heti tanulás, a little more alive

/// The weekly lesson as a tile: the change as one big signed number with the drawn trend bleeding off the corner,
/// the week as seven day dots with their letters, the question and the two buttons kept.
struct MaTanulasScene: View {
    let card: TDWeeklyCard
    let onOpen: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 8) {
                        slideLabel("HETI TANULÁS")
                        slidePill(tdWeekRange(card.weekStart))
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(tdSigned(card.stepKcal)).font(RZType.number(56)).monospacedDigit()
                            .foregroundStyle(RZ.ink)
                        Text("kcal").rzLabel(RZ.copperText)
                    }
                    if !headlineIsNumber {
                        Text(tdCardHeadline(card)).font(RZType.title).foregroundStyle(RZ.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(spacing: 10) {
                        Text("\(tdKcal(card.appliedBaseKcal - card.stepKcal))").strikethrough().foregroundStyle(RZ.ink3)
                        Image(systemName: "arrow.right").foregroundStyle(RZ.copperText)
                        Text("\(tdKcal(card.appliedBaseKcal)) kcal").foregroundStyle(RZ.ink)
                    }
                    .font(RZType.number(18, relativeTo: .headline)).monospacedDigit()
                    week
                    if let line = tdSuspiciousLine(card) {
                        HStack(alignment: .top, spacing: 10) {
                            RZMedal("questionmark", size: 30, style: .cocoa)
                            Text(line).font(.subheadline).foregroundStyle(RZ.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .rzWell()
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityValue(headlineIsNumber ? tdCardHeadline(card) : "")
            .accessibilityHint("Megnyitja a heti tanulást")
            tanulasButtons
        }
        .padding(20)
        .tanulasRest()
    }

    /// „Az alapod N kcal-lal nőtt/csökkent” only repeats the big signed number: drop it then.
    private var headlineIsNumber: Bool { card.status == "updated" && card.stepKcal != 0 }

    @ViewBuilder private var tanulasButtons: some View {
        // Rosé: glass / pearl icon buttons — Ma's one copper pill is Atlas's „Beszéljük meg"
        HStack(spacing: 12) {
            RZIconAction("arrow.right", label: "Megnézem", style: .glass, action: onOpen)
            RZIconAction("checkmark", label: "Rendben", style: .glass, action: onDismiss)
                .accessibilityHint("Elrejti a kártyát")
            Spacer(minLength: 0)
        }
    }
}

private extension View {
    /// Rosé: the weekly learning card on the same pearl pane as every Ma block, a lilac wash for its hue.
    func tanulasRest() -> some View { self
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { RZPaneShape(radius: RZ.Radius.hero, lift: .raised, tint: VK.alvas.opacity(0.07)) }
    }
}

extension MaTanulasScene {
    private var week: some View {
        HStack(spacing: 8) {
            ForEach(Array(["H", "K", "Sz", "Cs", "P", "Sz", "V"].enumerated()), id: \.offset) { i, d in
                VStack(spacing: 6) {
                    Circle().fill(i < card.usableDays ? AnyShapeStyle(RZ.metal) : AnyShapeStyle(RZ.well)).frame(width: 18, height: 18)
                        .overlay(Circle().strokeBorder(i < card.usableDays ? RZ.glassRim : RZ.hairline, lineWidth: 0.8))
                    Text(d).font(RZType.display(12, .semibold, relativeTo: .caption)).foregroundStyle(RZ.ink3)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(card.usableDays) jó nap a hétből")
    }
}
