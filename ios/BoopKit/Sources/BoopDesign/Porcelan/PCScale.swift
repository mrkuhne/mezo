import SwiftUI
import UIKit

/// **A number set by dragging a ruler, in Porcelán** (Átépítés 1 · Keret, `mezo-r36n9.421.10`): `VKScale`'s behaviour
/// (decision #95: a finger-dragged ruler, a haptic tick every step, the faint neighbours a tap takes, a tap on the
/// number opens the keyboard, VoiceOver adjusts by a swipe) on Porcelán's surfaces. The number is read, so it sits in
/// a pressed-in well in the area's hue text; the ruler slides under a fixed pointer in the hue. The maths is
/// `VKScale`'s own (`snap`, `neighbours`, `neighbourCount`), so both rulers step the same way.
public struct PCScale: View {
    let label: String
    let value: Double
    let step: Double
    let range: ClosedRange<Double>
    let hue: PCHue
    let format: (Double) -> String
    let onChange: @MainActor @Sendable (Double) -> Void
    let onSet: (@MainActor @Sendable (String) -> Void)?

    @State private var dragStart: Double?
    @State private var draft = ""
    @FocusState private var editing: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(label: String, value: Double, step: Double, range: ClosedRange<Double>, hue: PCHue,
                format: @escaping (Double) -> String,
                onChange: @escaping @MainActor @Sendable (Double) -> Void,
                onSet: (@MainActor @Sendable (String) -> Void)? = nil) {
        self.label = label; self.value = value; self.step = max(0.001, step); self.range = range; self.hue = hue
        self.format = format; self.onChange = onChange; self.onSet = onSet
    }

    private var pxPerStep: CGFloat { step < 1 ? 9 : 12 }
    private var majorEvery: Int { step < 1 ? 10 : 5 }
    private let numberSize: CGFloat = 44

    public var body: some View {
        VStack(spacing: 10) {
            GeometryReader { g in
                let count = VKScale.neighbourCount(width: g.size.width, accessibility: typeSize.isAccessibilitySize)
                let around = VKScale.neighbours(of: VKScale.snap(value, step: step, range: range), step: step, range: range, count: count)
                HStack(spacing: 0) {
                    ForEach(0..<count, id: \.self) { i in neighbour(around[i], far: count - i > 1) }
                    number.frame(minWidth: 0, maxWidth: .infinity)
                    ForEach(0..<count, id: \.self) { i in neighbour(around[count + i], far: i > 0) }
                }
                .frame(width: g.size.width, height: g.size.height)
            }
            .frame(height: numberSize * 1.2 + 12)
            // the well keeps its height, so the number stops growing at xxxLarge (the value is spoken in full)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .background { PCPressed(radius: PC.wellRadius) }
            .contentShape(Rectangle())
            .highPriorityGesture(drag)

            ruler
                .frame(height: 26)
                .padding(.horizontal, 6)
                .contentShape(Rectangle())
                .highPriorityGesture(drag)
                .accessibilityHidden(true)
        }
        .padding(14)
        .background { PCRaised() }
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

    @ViewBuilder private var number: some View {
        if let onSet {
            TextField("", text: $draft)
                .keyboardType(step < 1 ? .decimalPad : .numberPad)
                .multilineTextAlignment(.center)
                .focused($editing)
                .font(PCFont.number(numberSize, .semibold, relativeTo: .largeTitle))
                .foregroundStyle(editing ? PC.actionText : hue.text)
                .lineLimit(1).minimumScaleFactor(0.6)
                .accessibilityLabel("\(label), beírható")
                .onAppear { draft = format(value) }
                .onChange(of: value) { if !editing { draft = format(value) } }
                .onChange(of: editing) { _, now in if now { draft = format(value) } else { onSet(draft); draft = format(value) } }
                // a typed value counts at once: the save button may be tapped with the keyboard still up
                .onChange(of: draft) { _, typed in if editing { onSet(typed) } }
                .toolbar {
                    if editing {
                        ToolbarItemGroup(placement: .keyboard) {
                            Spacer()
                            PCSystemButton { editing = false } label: { Image(systemName: "checkmark") }
                                .accessibilityLabel("Kész")
                        }
                    }
                }
        } else {
            Text(format(value))
                .font(PCFont.number(numberSize, .semibold, relativeTo: .largeTitle)).foregroundStyle(hue.text)
                .contentTransition(.numericText())
                .lineLimit(1).minimumScaleFactor(0.6)
        }
    }

    @ViewBuilder private func neighbour(_ v: Double?, far: Bool) -> some View {
        Button { if let v { commit(v) } } label: {
            // the number alone (no unit): the big value beside it already says what it is
            Text(v.map(VKScale.tickLabel) ?? " ")
                .font(PCFont.number(numberSize * (far ? 0.32 : 0.42), .semibold, relativeTo: .title3))
                .foregroundStyle(PC.ink3.opacity(far ? 0.45 : 0.8))
                .lineLimit(1).minimumScaleFactor(0.5)
                .frame(width: far ? 30 : 40).frame(maxHeight: .infinity).contentShape(Rectangle())
        }
        .buttonStyle(PCPlain())
        .disabled(v == nil)
        .accessibilityHidden(true)
    }

    /// Ticks slide under the fixed pointer; drawn, not laid out (a weight scale is hundreds of ticks).
    private var ruler: some View {
        Canvas { ctx, size in
            let mid = size.width / 2
            let half = Int(mid / pxPerStep) + 1
            let at = Int((value / step).rounded())
            for k in (at - half)...(at + half) {
                let v = Double(k) * step
                guard range.contains(v) || abs(v - range.lowerBound) < step / 2 || abs(v - range.upperBound) < step / 2
                else { continue }
                let x = mid + CGFloat((v - value) / step) * pxPerStep
                let major = k % majorEvery == 0
                let current = k == at
                let h: CGFloat = current ? size.height : (major ? size.height * 0.7 : size.height * 0.45)
                let w: CGFloat = current ? 3.6 : 2.4
                let rect = CGRect(x: x - w / 2, y: size.height - h, width: w, height: h)
                ctx.fill(Path(roundedRect: rect, cornerRadius: w / 2),
                         with: .color(current ? hue.strong : PC.ink3.opacity(major ? 0.42 : 0.22)))
            }
        }
        .mask {
            LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.18),
                                   .init(color: .black, location: 0.82), .init(color: .clear, location: 1)],
                           startPoint: .leading, endPoint: .trailing)
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .local)
            .onChanged { g in
                let start = dragStart ?? value
                if dragStart == nil { dragStart = start; PCHaptics.prepare() }
                commit(start - Double(g.translation.width / pxPerStep) * step)
            }
            .onEnded { _ in dragStart = nil }
    }

    private func commit(_ raw: Double) {
        let clean = VKScale.snap(raw, step: step, range: range)
        guard clean != value else { return }
        PCHaptics.play(.step)
        onChange(clean)
    }
}
