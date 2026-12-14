import SwiftUI
import BoopCore
import BoopDesign

// Ma in the page rhythm (mezo-r36n9.342): Boop's message, the Rutin and the Heti tanulás as big scenes.

/// Atlas's morning card (text diet round 2, owner 2026-12-14): only the mood photograph, the word „Ma” and the white
/// „Beszéljük meg” pill. The pill opens the chat; the rest of the card opens Atlas's story page (his whole message and
/// the review of yesterday), also as an accessibility action.
struct MaBoopScene: View {
    let message: String
    let onOpen: () -> Void
    let onStory: () -> Void

    var body: some View {
        RZPhotoCard(photo: .ma, title: "Ma", button: "Beszéljük meg", buttonSymbol: nil,
                    buttonLabel: "Beszéljük meg Atlasszal", height: 250, action: onOpen)
            .contentShape(.rect)
            .onTapGesture(perform: onStory)
            .accessibilityElement(children: .contain)
            .accessibilityAction(named: "Atlas a mai napról", onStory)
            .accessibilityHint("Atlas üzenete: \(message)")
    }
}

// MARK: - Rutin (owner 2026-12-10: „a rutin izgalmas”; a painted card since 2026-12-11, mezo-r36n9.400)

/// The running Rutin on a pearl pane: the name in serif, the weeks as a road of small coins, the weight curve with its
/// target, and the three pillars as figures on cocoa medals.
struct MaRutinScene: View {
    let overview: EvadOverview
    let tap: () -> Void
    @State private var ring = 0.0

    var body: some View {
        let h = overview.head
        let target = Double(h.week) / Double(max(h.weeks, 1))
        Button(action: tap) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Rutin").rzLabel(RZ.copperText, tracking: 1.6)
                    Text(h.title).font(RZType.title).foregroundStyle(RZ.ink).multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                RZGaugeMedal(value: ring, text: "\(h.week)", hue: RZ.copper, size: 68)
            }
            .rzPane(padding: 16, radius: RZ.Radius.hero)
            .contentShape(Rectangle())
        }
        .buttonStyle(RZPress(scale: 0.985))
        .accessibilityElement(children: .combine)
        .accessibilityValue("\(h.week). hét a \(h.weeks)-ből")
        .accessibilityHint("Megnyitja a Rutint")
        .onAppear { withAnimation(.spring(duration: 1.1).delay(0.3)) { ring = target } }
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

/// The weekly lesson (text diet round 2): „Nézzük meg a hetet” in serif and the seven day coins under it, nothing else.
/// The whole card opens the week; „Rendben” (hide the card) lives in the context menu and as an accessibility action,
/// and the suspicious-day question waits on the week page.
struct MaTanulasScene: View {
    let card: TDWeeklyCard
    let onOpen: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Nézzük meg a hetet").font(RZType.title).foregroundStyle(RZ.ink)
                    .fixedSize(horizontal: false, vertical: true)
                week
            }
            .padding(20)
            .tanulasRest()
            .contentShape(Rectangle())
        }
        .buttonStyle(RZPress(scale: 0.985))
        .accessibilityElement(children: .combine)
        .accessibilityValue("\(tdWeekRange(card.weekStart)). \(card.usableDays) jó nap a hétből. \(tdCardHeadline(card))")
        .accessibilityHint("Megnyitja a heti tanulást")
        .accessibilityAction(named: "Rendben") { onDismiss() }
        .contextMenu { Button("Rendben") { onDismiss() } }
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
