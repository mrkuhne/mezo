import SwiftUI
import UIKit
import BoopDesign

/// How a 1–10 answer is given on a Porcelán check-in question. Three ways for the look round (`-pCheckinAnswer
/// dial|ruler|tiles`); the owner's pick stays, the others go before the merge.
enum PCheckinAnswerStyle: String {
    /// The Porcelán dial, grown big and set by the finger: drag up or down, or tap a point of the ring.
    case dial
    /// The canon's number control (`PCScale`): a ruler slides under a fixed pointer, the number pressed in above it.
    case ruler
    /// Ten raised numbers in two rows; the chosen one pressed in, in the hue.
    case tiles

    static var current: PCheckinAnswerStyle {
        #if DEBUG
        if let raw = UserDefaults.standard.string(forKey: "pCheckinAnswer"), let s = PCheckinAnswerStyle(rawValue: raw) { return s }
        #endif
        return .dial
    }
}

/// The answer to one 1–10 question, in the chosen style. The words of the two ends sit under it (spoken in the hint).
struct PCheckinAnswer: View {
    let value: Int
    let label: String
    let low: String
    let high: String
    let size: CGFloat
    var style: PCheckinAnswerStyle = .current
    let onChange: (Int) -> Void

    var body: some View {
        VStack(spacing: 8) {
            switch style {
            case .dial: PCheckinDial(value: value, label: label, low: low, high: high, size: size, onChange: onChange)
            case .ruler:
                PCScale(label: label, value: Double(value), step: 1, range: 1...10, hue: .recovery,
                        format: { "\(Int($0))" }, onChange: { [onChange] v in onChange(Int(v.rounded())) })
                    .padding(.horizontal, PC.margin)
            case .tiles: PCheckinNumberTiles(value: value, label: label, low: low, high: high, onChange: onChange)
            }
            HStack { Text(low); Spacer(minLength: 12); Text(high) }
                .font(PCFont.footnote.weight(.medium)).foregroundStyle(PC.ink2)
                .padding(.horizontal, style == .dial ? 44 : PC.margin + 4)
                .padding(.top, style == .dial ? -10 : 0)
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
                        set(Self.tapValue(g.location, side: size + 28))
                    }
            )
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityValue(CheckinDial.spokenValue(value, chosen: true))
            .accessibilityHint(CheckinDial.anchorsHint(low: low, high: high))
            .accessibilityAdjustableAction { dir in
                switch dir {
                case .increment: set(min(10, value + 1))
                case .decrement: set(max(1, value - 1))
                @unknown default: break
                }
            }
    }

    /// The value under a tap: the angle from the top, clockwise, as a tenth of the ring (1…10).
    static func tapValue(_ p: CGPoint, side: CGFloat) -> Int {
        let c = side / 2
        var deg = atan2(p.x - c, c - p.y) * 180 / .pi
        if deg < 0 { deg += 360 }
        return min(10, max(1, Int((deg / 36).rounded())))
    }
}

/// Ten raised numbers, two rows of five; the chosen one is pressed in, in the hue. One tap is one answer.
struct PCheckinNumberTiles: View {
    let value: Int
    let label: String
    let low: String
    let high: String
    let onChange: (Int) -> Void

    var body: some View {
        VStack(spacing: 12) {
            ForEach([1, 6], id: \.self) { start in
                HStack(spacing: 12) {
                    ForEach(start..<(start + 5), id: \.self) { k in tile(k) }
                }
            }
        }
        .padding(.horizontal, PC.margin)
        .sensoryFeedback(.selection, trigger: value)
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue(CheckinDial.spokenValue(value, chosen: true))
        .accessibilityHint(CheckinDial.anchorsHint(low: low, high: high))
        .accessibilityAdjustableAction { dir in
            switch dir {
            case .increment: onChange(min(10, value + 1))
            case .decrement: onChange(max(1, value - 1))
            @unknown default: break
            }
        }
    }

    private func tile(_ k: Int) -> some View {
        Button { onChange(k) } label: {
            Text("\(k)").font(PCFont.number(24, .semibold, relativeTo: .title2))
                .foregroundStyle(k == value ? PCHue.recovery.text : PC.ink)
                .frame(maxWidth: .infinity).frame(height: 58)
                .background {
                    if k == value { PCPressed(radius: 18, tint: .recovery) } else { PCRaised(radius: 18) }
                }
                .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(PCPress(tick: false))
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

/// The run's progress: one short bar per question, the answered ones and the shown one filled in the hue, the shown
/// one longer. Spoken as „N. kérdés a M-ből".
struct PCheckinSteps: View {
    let count: Int
    let index: Int

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<max(count, 0), id: \.self) { k in
                Capsule().fill(k <= index ? PCHue.recovery.strong : PC.ink3.opacity(0.25))
                    .frame(width: k == index ? 18 : 6, height: 6)
            }
        }
        .animation(PCMotion.component, value: index)
        .accessibilityElement()
        .accessibilityLabel("\(index + 1). kérdés a \(count)-ból")
    }
}
