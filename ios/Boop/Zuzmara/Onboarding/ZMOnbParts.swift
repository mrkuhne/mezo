import SwiftUI
import BoopCore
import BoopDesign

// Atlas · Zúzmara onboarding (mezo-r36n9.439 §5): the small private parts of the four steps. A parallel agent builds
// kit versions of the segmented control, step dots and slider; these `ZMOnb` ones are consolidated later.

// MARK: - step dots

/// The dotted step bar of the reference: a long glacier-white pill for the current step, small dots for the rest.
struct ZMOnbStepDots: View {
    let current: Int   // 1-based
    let total: Int
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        HStack(spacing: 7) {
            ForEach(1...total, id: \.self) { i in
                Capsule()
                    .fill(.white.opacity(i == current ? 0.95 : (i < current ? 0.6 : 0.32)))
                    .frame(width: i == current ? 26 : 7, height: 7)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(Capsule().fill(ZMOnbScrim.ink.opacity(0.32)))
        .animation(ZMMotion.resolve(ZMMotion.component, reduce: reduce), value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(current). lépés a \(total)-ből")
    }
}

// MARK: - segmented control

/// A two-or-three way segmented control (the sex choice). `selection` may be nil: nothing chosen yet.
struct ZMOnbSegmented: View {
    let options: [(title: String, value: String)]
    @Binding var selection: String?
    @Namespace private var ns
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        HStack(spacing: 3) {
            ForEach(options, id: \.value) { o in
                let on = selection == o.value
                Button {
                    withAnimation(ZMMotion.resolve(ZMMotion.component, reduce: reduce)) { selection = o.value }
                } label: {
                    Text(o.title).font(.body.weight(.semibold))
                        .foregroundStyle(on ? ZM.onSlate : ZM.ink)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background {
                            if on { Capsule().fill(ZM.glacier).matchedGeometryEffect(id: "seg", in: ns) }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Capsule().fill(ZM.sunk))
        .overlay(Capsule().strokeBorder(ZM.hairline, lineWidth: 1))
        .sensoryFeedback(.selection, trigger: selection)
    }
}

// MARK: - labelled frost slider

/// A labelled frost slider (the reference's): a thin track, a glacier fill, a round thumb, the range's ends named
/// underneath. Drag anywhere on it, or step with the two small buttons; VoiceOver adjusts by one `step`.
struct ZMOnbSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let label: String
    let unit: String
    let ends: (String, String)
    @State private var dragging = false

    private var fraction: Double { (value - range.lowerBound) / (range.upperBound - range.lowerBound) }

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                stepper(-1, label: "\(label) csökkentése")
                GeometryReader { g in
                    let w = g.size.width, knob: CGFloat = 30
                    let x = knob / 2 + (w - knob) * fraction
                    ZStack(alignment: .leading) {
                        Capsule().fill(ZM.frost).frame(height: 6)
                        Capsule().fill(ZM.glacier).frame(width: max(6, x), height: 6)
                        Circle().fill(ZM.milk)
                            .overlay(Circle().strokeBorder(ZM.glacier, lineWidth: 2.5))
                            .shadow(color: ZM.milkShade, radius: 4, y: 2)
                            .frame(width: knob, height: knob)
                            .scaleEffect(dragging ? 1.1 : 1)
                            .offset(x: x - knob / 2)
                    }
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { d in
                            dragging = true
                            let f = min(1, max(0, (d.location.x - knob / 2) / max(1, w - knob)))
                            let raw = range.lowerBound + f * (range.upperBound - range.lowerBound)
                            value = min(range.upperBound, max(range.lowerBound, (raw / step).rounded() * step))
                        }
                        .onEnded { _ in dragging = false })
                }
                .frame(height: 44)
                stepper(1, label: "\(label) növelése")
            }
            HStack {
                Text(ends.0); Spacer(); Text(ends.1)
            }
            .font(.caption.monospacedDigit()).foregroundStyle(ZM.ink3)
            .padding(.horizontal, 54)
            .accessibilityHidden(true)
        }
        .sensoryFeedback(.selection, trigger: value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue("\(Int(value)) \(unit)")
        .accessibilityAdjustableAction { d in nudge(d == .increment ? 1 : -1) }
    }

    private func nudge(_ dir: Double) {
        value = min(range.upperBound, max(range.lowerBound, value + dir * step))
    }

    private func stepper(_ dir: Double, label: String) -> some View {
        Button { nudge(dir) } label: {
            Text(dir < 0 ? "−" : "+").font(.title3.weight(.medium)).foregroundStyle(ZM.ink)
                .frame(width: 44, height: 44)
                .background(Circle().fill(ZM.sunk))
                .overlay(Circle().strokeBorder(ZM.hairline, lineWidth: 1))
        }
        .buttonStyle(ZMPressStyle(tick: false))
        .accessibilityLabel(label)
    }
}

// MARK: - frost ruler

/// The classic `RulerDial`'s behaviour (drag sideways, one tick per `step`, a labelled major tick every `major`,
/// the value snapped and clamped, a selection tick per step, adjustable for VoiceOver) in frost colours.
struct ZMOnbRuler: View {
    @Binding var value: Double
    let step: Double
    let range: ClosedRange<Double>
    let major: Int
    let label: (Double) -> String
    let a11yLabel: String
    @State private var base: Double?
    private let spacing: CGFloat = 12

    var body: some View {
        Canvas { ctx, size in
            let mid = size.width / 2
            let ticks = Int(size.width / spacing) / 2 + 2
            let center = (value / step).rounded()
            for k in -ticks...ticks {
                let n = center + Double(k), x = mid + CGFloat(k) * spacing
                guard n * step >= range.lowerBound - step / 2, n * step <= range.upperBound + step / 2 else { continue }
                let isMajor = Int(n) % major == 0, isHalf = Int(n) % max(1, major / 2) == 0
                let len: CGFloat = isMajor ? 30 : (isHalf ? 20 : 12)
                let fade = max(0.1, 1 - abs(Double(k)) / Double(ticks))
                var p = Path(); p.move(to: CGPoint(x: x, y: 6)); p.addLine(to: CGPoint(x: x, y: 6 + len))
                ctx.stroke(p, with: .color((isMajor ? ZM.ink2 : ZM.steel).opacity(0.85 * fade)), lineWidth: isMajor ? 1.6 : 1)
                if isMajor {
                    ctx.draw(Text(label(n * step)).font(.caption2.monospacedDigit()).foregroundColor(ZM.ink3.opacity(fade)),
                             at: CGPoint(x: x, y: 52))
                }
            }
        }
        .frame(height: 64)
        .overlay { Capsule().fill(ZM.glacier).frame(width: 3, height: 42).offset(y: -7).shadow(color: ZM.glacier.opacity(0.5), radius: 4) }
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { g in
                if base == nil { base = value }
                let v = (base ?? value) - Double(g.translation.width / spacing) * step
                value = min(range.upperBound, max(range.lowerBound, (v / step).rounded() * step))
            }
            .onEnded { _ in base = nil })
        .sensoryFeedback(.selection, trigger: value)
        .accessibilityElement()
        .accessibilityLabel(a11yLabel)
        .accessibilityValue(label(value))
        .accessibilityAdjustableAction { d in
            value = min(range.upperBound, max(range.lowerBound, value + (d == .increment ? step : -step)))
        }
    }
}

// MARK: - buttons, problem card, field heads

/// The full-width primary action of a step (glacier capsule) and the quiet text action under it.
struct ZMOnbButton: View {
    enum Kind { case primary, quiet }
    let title: String
    var kind: Kind = .primary
    var busy = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if busy { ProgressView().controlSize(.small).tint(ZM.onSlate) }
                Text(title).font(.body.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(kind == .primary ? ZM.onSlate : ZM.ink2)
            .frame(maxWidth: .infinity, minHeight: kind == .primary ? 52 : 44)
            .background { if kind == .primary { Capsule().fill(ZM.glacier) } }
            .contentShape(Capsule())
        }
        .buttonStyle(ZMPressStyle(tick: kind == .primary))
    }
}

/// The classic `problemCard` in the kit: a tinted tile with a drawn mark, the same text.
struct ZMOnbProblem: View {
    let text: String
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("!").font(.footnote.weight(.bold)).foregroundStyle(ZM.watch)
                .frame(width: 22, height: 22).overlay(Circle().strokeBorder(ZM.watch, lineWidth: 1.5))
                .accessibilityHidden(true)
            Text(text).font(.subheadline.weight(.medium)).zmInk(.primary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: ZM.radiusSmall, style: .continuous).fill(ZM.watch.opacity(0.12)))
        .overlay(RoundedRectangle(cornerRadius: ZM.radiusSmall, style: .continuous).strokeBorder(ZM.watch.opacity(0.55), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

/// The deep slate of the window scrims (the kit's own is internal).
enum ZMOnbScrim { static let ink = Color(.sRGB, red: 11 / 255, green: 26 / 255, blue: 40 / 255) }
