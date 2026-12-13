import SwiftUI
import UIKit
import BoopDesign

/// Each check-in item's look (mezo-r36n9.340 spec §5.7, from the approved spike): a light and a strong hue for the dial
/// and the figure, a deep tone for the moving ground, and the figure that acts the value out.
struct CheckinLook {
    let light: Color
    let strong: Color
    let deep: Color
    let figure: CheckinFigure.Kind

    var hue: VKHue { VKHue(strong: strong, light: light) }
}

enum CheckinPalette {
    private static func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }

    static let looks: [String: CheckinLook] = [
        "energy": .init(light: rgb(1, 0.80, 0.35), strong: rgb(0.98, 0.52, 0.13), deep: rgb(0.55, 0.20, 0.10), figure: .battery),
        "mood": .init(light: rgb(1, 0.74, 0.82), strong: rgb(0.95, 0.38, 0.62), deep: rgb(0.40, 0.14, 0.40), figure: .cloud),
        "stress": .init(light: rgb(0.70, 0.84, 1), strong: rgb(0.36, 0.56, 0.98), deep: rgb(0.12, 0.18, 0.45), figure: .spring),
        "body": .init(light: rgb(0.55, 0.92, 0.70), strong: rgb(0.13, 0.72, 0.50), deep: rgb(0.04, 0.30, 0.24), figure: .body),
        "mental": .init(light: rgb(0.78, 0.72, 1), strong: rgb(0.43, 0.36, 0.95), deep: rgb(0.16, 0.12, 0.42), figure: .bulb),
        "motivation": .init(light: rgb(0.86, 0.62, 1), strong: rgb(0.58, 0.30, 0.90), deep: rgb(0.20, 0.08, 0.38), figure: .bolt),
        "hunger": .init(light: rgb(0.80, 0.95, 0.45), strong: rgb(0.50, 0.78, 0.20), deep: rgb(0.18, 0.32, 0.08), figure: .plate),
        "craving": .init(light: rgb(1, 0.82, 0.62), strong: rgb(0.86, 0.52, 0.26), deep: rgb(0.38, 0.18, 0.08), figure: .cookie),
        "rested": .init(light: rgb(0.75, 0.80, 1), strong: rgb(0.40, 0.46, 0.85), deep: rgb(0.10, 0.12, 0.32), figure: .moon),
        "soreness": .init(light: rgb(0.74, 0.78, 0.88), strong: rgb(0.40, 0.45, 0.58), deep: rgb(0.12, 0.14, 0.22), figure: .dumbbell),
        "pain": .init(light: rgb(1, 0.66, 0.72), strong: rgb(0.90, 0.30, 0.42), deep: rgb(0.36, 0.08, 0.16), figure: .pain),
        "digestion": .init(light: rgb(0.70, 0.95, 0.78), strong: rgb(0.30, 0.74, 0.50), deep: rgb(0.06, 0.28, 0.18), figure: .stomach),
        "connection": .init(light: rgb(0.62, 0.92, 0.95), strong: rgb(0.16, 0.66, 0.78), deep: rgb(0.04, 0.24, 0.30), figure: .connect),
        "day": .init(light: rgb(0.60, 0.90, 0.95), strong: rgb(0.15, 0.55, 0.70), deep: rgb(0.04, 0.20, 0.28), figure: .scale),
    ]

    static func look(_ key: String) -> CheckinLook {
        let own = looks[key] ?? looks["energy"]!
        // Fényasztal: every question in the one cyan light; the figure still acts the value out.
        guard FALook.enabled else { return own }
        return CheckinLook(light: FA.lightHi, strong: FA.light, deep: FA.lightDeep, figure: own.figure)
    }
}

/// The question screen's moving gradient ground in the item's hues (Reduce Motion → still).
struct CheckinMeshGround: View {
    let look: CheckinLook
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { t in
            let s = reduceMotion ? 0 : t.date.timeIntervalSinceReferenceDate
            let dx = Float(sin(s * 0.35) * 0.12), dy = Float(cos(s * 0.28) * 0.10)
            MeshGradient(width: 3, height: 3, points: [
                [0, 0], [0.5, 0], [1, 0],
                [0, 0.5], [0.55 + dx, 0.42 + dy], [1, 0.5],
                [0, 1], [0.5, 1], [1, 1],
            ], colors: FALook.enabled ? [
                FA.ground2, look.strong.opacity(0.30), FA.ground2,
                FA.ground, look.deep.opacity(0.35), FA.ground,
                FA.ground, FA.ground, FA.ground,
            ] : [
                look.strong, look.light, look.strong.opacity(0.9),
                look.deep, look.strong, look.light.opacity(0.85),
                VK.ground, look.deep, VK.ground,
            ])
            .overlay { if FALook.enabled { FAGrid().stroke(FA.lineSoft.opacity(0.5), lineWidth: 0.5) } }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// The big answer dial: drag up/down (26 pt a step) or tap a point of the arc (start 135°, sweep 270°); a firm haptic
/// click each step (a prepared UIKit generator: the soft SwiftUI `.sensoryFeedback` was not felt on the phone). VoiceOver: the item and the value, adjustable ±1.
struct CheckinDial: View {
    let value: Int
    let label: String
    let hue: VKHue
    let size: CGFloat
    /// The two ends' words, read to VoiceOver (the on-screen anchors are hidden from it).
    var low: String? = nil
    var high: String? = nil
    /// False while nothing is picked yet (the evening balance): VoiceOver hears „még nincs megadva".
    var chosen = true
    let onChange: (Int) -> Void
    @State private var dragBase: Int?
    @State private var click = UIImpactFeedbackGenerator(style: .rigid)

    private func set(_ next: Int) {
        guard next != value else { return }
        click.impactOccurred(intensity: 1.0)
        click.prepare()
        onChange(next)
    }

    var body: some View {
        VKDialRing(value: Double(value), max: 10, word: "a 10-ből", hue: hue, size: size, endLabels: false, accessibilityName: label, followsTouch: true)
            .allowsHitTesting(false)
            .frame(width: size * 1.1, height: size * 1.05)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        if abs(g.translation.height) < 4 && abs(g.translation.width) < 4 { if dragBase == nil { click.prepare() }; dragBase = value; return }
                        let base = dragBase ?? value
                        let next = min(10, max(1, base - Int((g.translation.height / 26).rounded())))
                        if next != value { withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) { set(next) } }
                    }
                    .onEnded { g in
                        defer { dragBase = nil }
                        guard abs(g.translation.height) < 4 && abs(g.translation.width) < 4 else { return }
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { set(Self.tapValue(g.location, size: size)) }
                    }
            )
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityValue(Self.spokenValue(value, chosen: chosen))
            .accessibilityHint(low.flatMap { l in high.map { Self.anchorsHint(low: l, high: $0) } } ?? "")
            .accessibilityAdjustableAction { dir in
                switch dir {
                case .increment: set(min(10, value + 1))
                case .decrement: set(max(1, value - 1))
                @unknown default: break
                }
            }
    }

    static func anchorsHint(low: String, high: String) -> String { "1: \(low), 10: \(high)" }

    static func spokenValue(_ value: Int, chosen: Bool) -> String { chosen ? "\(value) a 10-ből" : "még nincs megadva" }

    /// The value under a tap on the 270° arc that starts at 135° (the bottom-left).
    static func tapValue(_ p: CGPoint, size: CGFloat) -> Int {
        let c = CGPoint(x: size * 0.55, y: size * 0.525)
        var deg = atan2(p.y - c.y, p.x - c.x) * 180 / .pi
        if deg < 0 { deg += 360 }
        var rel = deg - 135
        if rel < 0 { rel += 360 }
        if rel > 270 { rel = rel > 315 ? 0 : 270 }
        return 1 + Int((rel / 270 * 9).rounded())
    }
}
