import SwiftUI
import BoopCore
import BoopDesign

// Test's hero (round 3, mezo-r36n9.439): the light figure with the measured values standing where they were measured.
// It takes over the Egészségfigyelő tile's states and taps; the same `TestState`, nothing new is read.

/// One measured value on the figure.
struct ZMBodyPoint: Identifiable, Equatable {
    /// Where its label stands: two rows on either side.
    enum Seat: CaseIterable { case rightTop, rightLow, leftTop, leftLow }
    let id: String
    let name: String
    let value: String
    let unit: String
    let off: Bool
    let seat: Seat
    let anchor: ZMFigureAnchor
    let spoken: String
}

enum ZMBodyPoints {
    /// The values a seat may show, in order; one that is off the usual goes first.
    private static let seats: [(ZMBodyPoint.Seat, ZMFigureAnchor, [String])] = [
        (.rightTop, .heart, ["restingHr", "rhr"]), (.rightLow, .heart, ["hrv"]), (.leftTop, .chest, ["respRate", "resp", "spo2"]), (.leftLow, .wristLeft, ["wristTemp", "temp"]),
    ]

    /// At most four points, only from values that were really measured: no reading, no point.
    static func build(_ metrics: [TestState.Metric]) -> [ZMBodyPoint] {
        seats.compactMap { seat, anchor, ids in
            let have = ids.compactMap { id in metrics.first { $0.id == id && $0.measured && $0.value != nil } }
            guard let m = have.first(where: isOff) ?? have.first, let value = m.value else { return nil }
            let name = m.title.components(separatedBy: " · ").first ?? m.title
            return ZMBodyPoint(id: m.id, name: name, value: value, unit: m.unit, off: isOff(m), seat: seat, anchor: anchor, spoken: m.accessibility)
        }
    }

    static func isOff(_ m: TestState.Metric) -> Bool { m.status?.color == VK.worse }

    /// One light per place; red when any value there is off.
    static func lights(_ points: [ZMBodyPoint]) -> [ZMFigureLight] {
        ZMFigureAnchor.allCases.compactMap { a in
            let here = points.filter { $0.anchor == a }
            guard !here.isEmpty else { return nil }
            let off = here.contains(where: \.off)
            return ZMFigureLight(a.rawValue, at: [a], strength: off ? 1 : 0.72, color: off ? Color(red: 1, green: 0.36, blue: 0.33) : ZMMaHeroLights.heart,
                                 size: off ? 1.25 : (a == .heart ? 1.05 : 0.7))
        }
    }

    /// The off values no point can show (body fat, VO₂max…): named in words instead.
    static func unplaced(_ hero: TestState.Hero, _ points: [ZMBodyPoint]) -> [String] {
        hero.off.filter { name in !points.contains { $0.off && ($0.name == name || $0.name.hasPrefix(name)) } }
    }
}

struct ZMTestFigureHero: View {
    let hero: TestState.Hero
    let metrics: [TestState.Metric]
    /// Opens the Egészségfigyelő page, at one value when a point was tapped.
    let onOpen: (String?) -> Void
    let onConnect: () -> Void
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.colorScheme) private var scheme
    @Environment(\.zmWeather) private var weather

    private let height: CGFloat = 376
    private let pose = ZMFigurePose(unit: 63, x: 0.5, top: 30)
    private var big: Bool { type.isAccessibilitySize }

    var body: some View {
        let points = hero.loading ? [] : ZMBodyPoints.build(metrics)
        let words = ZMBodyPoints.unplaced(hero, points)
        VStack(spacing: ZM.gap) {
            ZMFigureWindow(.test, height: height, pose: pose, lights: ZMBodyPoints.lights(points)) {
                ZStack(alignment: .topLeading) {
                    // the whole picture opens the page; the points and the button above it open their own thing
                    Button { onOpen(nil) } label: { Color.clear.contentShape(.rect) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(spoken)
                        .accessibilityHint("Megnyitja az Egészségfigyelőt")
                    if !big { labels(points) }
                    badge.padding(14).allowsHitTesting(false)
                    foot(points: points, words: words)
                }
            }
            if big { rows(points) }
        }
    }

    private var dark: Bool { (weather ?? .calm).skyIsDark(night: scheme == .dark) }
    private var ink: Color { dark ? .white : Color(red: 0.07, green: 0.13, blue: 0.20) }

    // MARK: - the points

    private func labels(_ points: [ZMBodyPoint]) -> some View {
        GeometryReader { g in
            let w = g.size.width
            ForEach(points) { p in
                let y = row(p.seat), right = p.seat == .rightTop || p.seat == .rightLow
                let dot = pose.point(p.anchor, width: w)
                // a hairline from the label to its place on the body
                Path { path in
                    // a narrow phone: the wrist stands right beside its label, no line needed
                    guard right || dot.x - 9 > 96 else { return }
                    path.move(to: CGPoint(x: right ? w - 94 : 88, y: y))
                    path.addLine(to: CGPoint(x: dot.x + (right ? 13 : -9), y: dot.y))
                }
                .stroke(p.off ? ZM.watch : ink.opacity(0.45), style: StrokeStyle(lineWidth: 1, lineCap: .round))
                .allowsHitTesting(false)
                Button { onOpen(p.id) } label: { label(p) }
                    .buttonStyle(ZMPressStyle())
                    .accessibilityLabel(p.spoken)
                    .accessibilityHint("Megnyitja a grafikonját")
                    .frame(width: 76, height: 52)
                    .position(x: right ? w - 12 - 38 : 12 + 38, y: y)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func row(_ s: ZMBodyPoint.Seat) -> CGFloat {
        switch s { case .rightTop: 112; case .rightLow: 196; case .leftTop: 150; case .leftLow: 278 }
    }

    private func label(_ p: ZMBodyPoint) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                ZMTestMetricGlyph(id: p.id, size: 12)
                Text(short(p)).font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(ink.opacity(0.78))
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(p.value).font(.system(.title2, weight: .light).monospacedDigit())
                Text(p.unit).font(.caption2.weight(.medium))
            }
            .foregroundStyle(p.off ? ZM.watch : ink)
            .lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .contentShape(.rect)
    }

    private func short(_ p: ZMBodyPoint) -> String {
        switch p.id { case "restingHr", "rhr": "Pulzus"; case "respRate", "resp": "Légzés"; case "wristTemp", "temp": "Csukló"; case "spo2": "Véroxigén"; default: p.name }
    }

    /// The largest text sizes: the points as rows under the picture.
    private func rows(_ points: [ZMBodyPoint]) -> some View {
        ForEach(points) { p in
            ZMTapTile(.milk, padding: 14, label: p.spoken, hint: "Megnyitja a grafikonját", action: { onOpen(p.id) }) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(short(p)).font(.footnote).foregroundStyle(ZM.ink2)
                    ZMNumeral(p.value, unit: p.unit, size: 24).foregroundStyle(p.off ? ZM.watch : ZM.ink)
                }
            }
        }
    }

    // MARK: - the verdict

    private var badge: some View {
        Group {
            if let d = hero.dial {
                let n = Double(max(d.checked, 1))
                ZMTickBadge("\(d.normal)/\(d.checked)", lit: Double(d.normal) / n, off: Double(d.checked - d.normal) / n, size: 54)
            } else if hero.loading {
                ZMTickBadge("–", lit: 0, size: 54).opacity(0.5).zmShimmer()
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityHidden(true)
    }

    /// Words only where the picture cannot speak: nothing measured yet, or an off value with no place on the body.
    @ViewBuilder private func foot(points: [ZMBodyPoint], words: [String]) -> some View {
        let empty = points.isEmpty && !hero.loading
        if empty || !words.isEmpty || hero.connect {
            VStack(alignment: .leading, spacing: 10) {
                Spacer(minLength: 0)
                if empty {
                    Text(hero.headline).font(.system(.headline, design: .serif).weight(.medium)).foregroundStyle(ZM.ink)
                        .lineLimit(3).minimumScaleFactor(0.8).accessibilityHidden(true)
                } else {
                    ForEach(words, id: \.self) { name in
                        HStack(spacing: 6) {
                            Circle().fill(ZM.watch).frame(width: 7, height: 7)
                            Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink).lineLimit(1)
                        }
                        .accessibilityHidden(true)
                    }
                }
                if hero.connect {
                    ZMButton("Kapcsold össze", kind: .primary, action: onConnect)
                        .accessibilityHint("Megnyitja az Egészség app összekapcsolását")
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            .background(alignment: .bottom) {
                LinearGradient(colors: [ZM.milk.opacity(0), ZM.milk.opacity(0.94)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 170).allowsHitTesting(false)
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
    }

    private var spoken: String {
        "Egészségfigyelő. " + (hero.loading ? "Töltöm." : hero.headline + ". " + hero.sentence)
            + (hero.dial.map { " \($0.normal) a \($0.checked) értékből normál." } ?? "")
            + (hero.off.isEmpty ? "" : " Eltér: " + hero.off.joined(separator: ", ") + ".")
    }
}
