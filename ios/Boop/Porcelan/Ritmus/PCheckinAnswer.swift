import SwiftUI
import UIKit
import BoopDesign

/// The answer to one 1–10 question: the big dial (owner's pick of the look round, 2026-12-19: „A tárcsa"), the words of
/// the two ends under it (spoken in the hint).
struct PCheckinAnswer: View {
    let value: Int
    let label: String
    let low: String
    let high: String
    let size: CGFloat
    let onChange: (Int) -> Void

    var body: some View {
        VStack(spacing: 8) {
            PCheckinDial(value: value, label: label, low: low, high: high, size: size, onChange: onChange)
            HStack { Text(low); Spacer(minLength: 12); Text(high) }
                .font(PCFont.footnote.weight(.medium)).foregroundStyle(PC.ink2)
                .padding(.horizontal, 44)
                .padding(.top, -10)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .accessibilityHidden(true)
        }
    }
}

/// The big answer dial: `PCDial`'s groove and glazed arc, set by the finger. Drag up or down (26 pt a step) or tap a
/// point of the ring (the arc starts at the top and runs clockwise); a firm click each step, as the old dial (a prepared
/// UIKit generator: the soft SwiftUI feedback was not felt on the phone). VoiceOver: the item and the value, ±1.
struct PCheckinDial: View {
    let value: Int
    let label: String
    let low: String
    let high: String
    let size: CGFloat
    /// false = no answer yet (the evening's balance before its first touch): spoken as not chosen.
    var chosen: Bool = true
    let onChange: (Int) -> Void
    @State private var dragBase: Int?
    @State private var click = UIImpactFeedbackGenerator(style: .rigid)

    private func set(_ next: Int) {
        guard next != value || !chosen else { return }
        click.impactOccurred(intensity: 1.0)
        click.prepare()
        onChange(next)
    }

    var body: some View {
        PCDial(value: Double(value), max: 10, hue: .recovery, size: size, valueText: "\(value)", unit: "a 10-ből",
               accessibilityName: label)
            .allowsHitTesting(false)
            .background {
                // the dial is a control here: it sits on a raised plinth, so it reads as something to touch
                PCRaised(radius: size / 2 + 14).padding(-14)
            }
            .frame(width: size + 28, height: size + 28)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        if abs(g.translation.height) < 4 && abs(g.translation.width) < 4 { if dragBase == nil { click.prepare() }; dragBase = value; return }
                        let base = dragBase ?? value
                        let next = min(10, max(1, base - Int((g.translation.height / 26).rounded())))
                        if next != value { set(next) }
                    }
                    .onEnded { g in
                        defer { dragBase = nil }
                        guard abs(g.translation.height) < 4 && abs(g.translation.width) < 4 else { return }
                        if let v = Self.tapValue(g.location, side: size + 28) { set(v) }
                    }
            )
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityValue(CheckinDial.spokenValue(value, chosen: chosen))
            .accessibilityHint(CheckinDial.anchorsHint(low: low, high: high))
            .accessibilityAdjustableAction { dir in
                switch dir {
                case .increment: set(min(10, value + 1))
                case .decrement: set(max(1, value - 1))
                @unknown default: break
                }
            }
    }

    /// The value under a tap: the angle from the top, clockwise, as a tenth of the ring (1…10). The middle (the number)
    /// is not the ring: a tap there changes nothing.
    static func tapValue(_ p: CGPoint, side: CGFloat) -> Int? {
        let c = side / 2
        guard hypot(p.x - c, p.y - c) >= side * 0.28 else { return nil }
        var deg = atan2(p.x - c, c - p.y) * 180 / .pi
        if deg < 0 { deg += 360 }
        return min(10, max(1, Int((deg / 36).rounded())))
    }
}

/// The run's progress: one short bar per question, the answered ones and the shown one filled in the hue, the shown
/// one longer. Spoken as „N. kérdés az M-ből" (the article and the suffix follow the number).
struct PCheckinSteps: View {
    let count: Int
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<max(count, 0), id: \.self) { k in
                Capsule().fill(k <= index ? PCHue.recovery.strong : PC.ink3.opacity(0.25))
                    .frame(width: k == index ? 18 : 6, height: 6)
            }
        }
        .animation(reduceMotion ? nil : PCMotion.component, value: index)
        .accessibilityElement()
        .accessibilityLabel(Self.spoken(index: index, count: count))
    }

    /// „2. kérdés az 5-ből", „3. kérdés a 6-ból".
    static func spoken(index: Int, count: Int) -> String { "\(index + 1). kérdés \(mezoOf(count))" }
}
