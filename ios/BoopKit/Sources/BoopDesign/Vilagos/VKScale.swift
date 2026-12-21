import SwiftUI
import UIKit

// MARK: - The scale in the new look (S6, `mezo-r36n9.288.10`): `NKScale`'s behaviour, §11 dress.

/// **A number he sets by dragging a scale** — the owner's ask of 2026-11-23 („súly és ismétlés legyen görgetős /
/// tekerős"), the weight in **0,5 kg** steps. The number stays big; beside it the steps below and above sit faint (two
/// a side when they fit) and a tap takes one; under it a small equalizer strip in the step counter's style slides
/// under the lit tick (owner, 2026-12-08, `mezo-r36n9.288.17`): drag left for more, right for less, every step a
/// haptic tick. A tap on the number still opens the keyboard, because 62,5 kg on a strange machine is faster typed.
/// The ticks between the plan and the value are half-lit, so he sees how far from the plan he is.
public struct VKScale: View {
    let label: String
    let value: Double
    let step: Double
    let range: ClosedRange<Double>
    let hue: Color
    /// The small word after the label („TERV", „ELŐZŐ"); nil for none. It also dims the number: a value that is
    /// not yet his is shown quieter, as the stepper did.
    let tag: String?
    /// The plan's value, marked on the ruler when it is in view.
    let plan: Double?
    let format: (Double) -> String
    let onChange: @MainActor @Sendable (Double) -> Void
    /// Typing instead of dragging. `nil` keeps the number read-only.
    let onSet: (@MainActor @Sendable (String) -> Void)?

    /// The value the drag started from; nil between drags.
    @State private var dragStart: Double?
    @State private var draft = ""
    @FocusState private var editing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(label: String, value: Double, step: Double, range: ClosedRange<Double>, hue: Color,
                tag: String? = nil, plan: Double? = nil,
                format: @escaping (Double) -> String,
                onChange: @escaping @MainActor @Sendable (Double) -> Void,
                onSet: (@MainActor @Sendable (String) -> Void)? = nil) {
        self.label = label; self.value = value; self.step = max(0.001, step); self.range = range; self.hue = hue
        self.tag = tag; self.plan = plan; self.format = format; self.onChange = onChange; self.onSet = onSet
    }

    /// Points per step. Half-kilo steps at 9 pt put a 2,5 kg plate 45 pt apart — one short pull of a thumb; whole
    /// steps (reps) get more room.
    private var pxPerStep: CGFloat { step < 1 ? 9 : 12 }
    /// A taller tick every so many steps, with its number: 5 kg on the weight scale, 5 reps on the rep scale.
    private var majorEvery: Int { step < 1 ? 10 : 5 }
    private var numberSize: CGFloat { 40 }

    public var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 5) {
                Text(label).font(.subheadline.weight(.semibold))
                if let tag { Text("· \(tag)").font(.subheadline).foregroundStyle(VK.ink3) }
            }
            .foregroundStyle(VK.ink2)

            // Drag sideways anywhere on the row or the strip, or tap a neighbour. At the largest text sizes the
            // neighbours step aside so the number keeps its room.
            GeometryReader { g in
                let count = Self.neighbourCount(width: g.size.width, accessibility: typeSize.isAccessibilitySize)
                let around = Self.neighbours(of: Self.snap(value, step: step, range: range), step: step, range: range, count: count)
                HStack(spacing: 0) {
                    ForEach(0..<count, id: \.self) { i in
                        neighbour(around[i], far: count - i > 1, plan: i == count - 1 && (plan.map { $0 < value } ?? false))
                    }
                    number.frame(minWidth: 0, maxWidth: .infinity)
                    ForEach(0..<count, id: \.self) { i in
                        neighbour(around[count + i], far: i > 0, plan: i == 0 && (plan.map { $0 > value } ?? false))
                    }
                }
                .padding(.horizontal, 8)
                .frame(width: g.size.width, height: g.size.height)
            }
            .frame(height: numberSize * 1.18 + 4)
            .contentShape(Rectangle())
            .highPriorityGesture(drag)

            ruler
                .frame(height: 22)
                .padding(.horizontal, 10)
                .contentShape(Rectangle())
                .highPriorityGesture(drag)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background { VKCardBackground() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(label): \(format(value))")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: commit(value + step)
            case .decrement: commit(value - step)
            default: break
            }
        }
    }

    // MARK: the number

    @ViewBuilder private var number: some View {
        if let onSet {
            TextField("", text: $draft)
                .keyboardType(step < 1 ? .decimalPad : .numberPad)
                .multilineTextAlignment(.center)
                .focused($editing)
                .font(.system(size: numberSize, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(editing ? hue : (tag == nil ? hue : VK.ink2))
                .lineLimit(1).minimumScaleFactor(0.6)
                .frame(height: numberSize * 1.18)
                .accessibilityLabel("\(label), beírható")
                .onAppear { draft = format(value) }
                // While he types, the field is his; the moment he leaves it the typed value is committed and the
                // page's own text takes over again.
                .onChange(of: value) { if !editing { draft = format(value) } }
                .onChange(of: editing) { _, now in if now { draft = format(value) } else { onSet(draft); draft = format(value) } }
                .toolbar {
                    if editing {
                        ToolbarItemGroup(placement: .keyboard) {
                            Spacer()
                            Button("Kész") { editing = false }
                        }
                    }
                }
        } else {
            Text(format(value))
                .font(.system(size: numberSize, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(tag == nil ? hue : VK.ink2)
                .contentTransition(.numericText())
                .lineLimit(1).minimumScaleFactor(0.6)
                .frame(height: numberSize * 1.18)
        }
    }

    /// A step down or up, faint (the far one fainter and smaller); a tap takes it. A dot under the near one when the
    /// plan lies that way.
    @ViewBuilder private func neighbour(_ v: Double?, far: Bool, plan towardPlan: Bool) -> some View {
        let inRange = v != nil
        Button { if let v { commit(v) } } label: {
            VStack(spacing: 3) {
                Text(v.map(format) ?? " ")
                    .font(.system(size: numberSize * (far ? 0.32 : 0.42), weight: .semibold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(VK.fg.opacity(far ? 0.16 : 0.30))
                    .lineLimit(1).minimumScaleFactor(0.5)
                Circle().fill(hue).frame(width: 4, height: 4).opacity(towardPlan && inRange ? 0.9 : 0)
            }
            .frame(width: far ? 26 : 36).frame(maxHeight: .infinity).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!inRange)
        .accessibilityHidden(true)
    }

    // MARK: the ruler

    /// Ticks slide under a fixed pointer. Drawn, not laid out: a weight scale is six hundred ticks, and a drawing
    /// costs nothing to move.
    private var ruler: some View {
        // The step counter's equalizer (`VKTickBar`): round-capped ticks, the one under the value lit in the hue
        // with a glow, the ticks between the plan and the value half-lit, the rest white 12 %.
        Canvas { ctx, size in
            let mid = size.width / 2
            let half = Int(mid / pxPerStep) + 1
            let at = Int((value / step).rounded())
            let planK = plan.map { Int(($0 / step).rounded()) }
            for k in (at - half)...(at + half) {
                let v = Double(k) * step
                guard range.contains(v) || abs(v - range.lowerBound) < step / 2 || abs(v - range.upperBound) < step / 2
                else { continue }
                let x = mid + CGFloat((v - value) / step) * pxPerStep
                let major = k % majorEvery == 0
                let current = k == at
                let between = planK.map { k != at && (min($0, at)...max($0, at)).contains(k) } ?? false
                let h: CGFloat = current ? size.height : (major ? size.height * 0.78 : size.height * 0.55)
                let w: CGFloat = current ? 3.4 : 2.6
                let rect = CGRect(x: x - w / 2, y: (size.height - h) / 2, width: w, height: h)
                let tick = Path(roundedRect: rect, cornerRadius: w / 2)
                if current || between {
                    ctx.drawLayer { l in
                        l.addFilter(.shadow(color: hue.opacity(current ? 0.9 : 0.5), radius: current ? 5 : 3))
                        l.fill(tick, with: .color(current ? hue : hue.opacity(0.55)))
                    }
                } else {
                    ctx.fill(tick, with: .color(VK.fg.opacity(major ? 0.22 : 0.12)))
                }
            }
        }
        .mask {
            LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.18),
                                   .init(color: .black, location: 0.82), .init(color: .clear, location: 1)],
                           startPoint: .leading, endPoint: .trailing)
        }
    }

    /// „5", „62,5": the number under a tall tick, in the phone's own decimal comma.
    static func tickLabel(_ v: Double) -> String {
        v.rounded() == v ? "\(Int(v))" : String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",")
    }

    // MARK: dragging

    private var drag: some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .local)
            .onChanged { g in
                let start = dragStart ?? value
                if dragStart == nil { dragStart = start }
                // The ruler moves with the finger: pulling it left brings the higher values under the pointer.
                commit(start - Double(g.translation.width / pxPerStep) * step)
            }
            .onEnded { _ in dragStart = nil }
    }

    /// How many faint steps fit a side: two from 190 pt, one from 160 pt, none below (two scales side by side on a
    /// 320-pt phone leave ~135 pt each, and the number he logs must never be cut) or at accessibility text sizes.
    nonisolated public static func neighbourCount(width: CGFloat, accessibility: Bool) -> Int {
        if accessibility { return 0 }
        return width >= 190 ? 2 : (width >= 160 ? 1 : 0)
    }

    /// The faint steps beside the number: `count` below (farthest first), then `count` above (nearest first); a step
    /// outside the range is `nil`.
    nonisolated public static func neighbours(of value: Double, step: Double, range: ClosedRange<Double>, count: Int) -> [Double?] {
        func at(_ k: Int) -> Double? {
            let v = ((value + Double(k) * step) * 1000).rounded() / 1000
            return v >= range.lowerBound - step / 2 && v <= range.upperBound + step / 2 ? v : nil
        }
        return (0..<count).map { at($0 - count) } + (1...max(1, count)).prefix(count).map { at($0) }
    }

    /// Snaps to the step and the range, in thousandths so 0,1 + 0,2 lands on a clean number.
    nonisolated public static func snap(_ raw: Double, step: Double, range: ClosedRange<Double>) -> Double {
        let snapped = (raw / step).rounded() * step
        let clamped = min(range.upperBound, max(range.lowerBound, snapped))
        return (clamped * 1000).rounded() / 1000
    }

    /// Tells the page only when the number actually moved — and only then a haptic tick (his own drag or tap; the
    /// page prefilling a value never reaches here).
    private func commit(_ raw: Double) {
        let clean = Self.snap(raw, step: step, range: range)
        guard clean != value else { return }
        UISelectionFeedbackGenerator().selectionChanged()
        onChange(clean)
    }
}
