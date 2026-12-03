// Boop's scale in the RPG look (mezo-r36n9.247.2, #167): the same control as ios/BoopKit/.../Napkelte/Scale.swift —
// a big number, a ruler that slides under a fixed pointer, a tap on the number to type, VoiceOver steps it —
// only the type and the glass are the RPG kit's. Weight in 0,5 kg steps, reps in whole steps.
import SwiftUI

struct RpgScale: View {
    let label: String
    let value: Double
    let step: Double
    let range: ClosedRange<Double>
    var tag: String? = nil              // „terv": the value is not his yet, so the number is quieter
    var plan: Double? = nil             // the plan's value, a small mark on the ruler
    let format: (Double) -> String
    let onChange: (Double) -> Void
    var onSet: ((String) -> Void)? = nil

    @State private var dragStart: Double?
    @State private var draft = ""
    @FocusState private var editing: Bool

    private var pxPerStep: CGFloat { step < 1 ? 9 : 14 }
    private var majorEvery: Int { step < 1 ? 10 : 5 }

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                Cap(label).lineLimit(1).minimumScaleFactor(0.7)
                if let tag { Cap("· \(tag)", C.amber) }
            }
            .padding(.top, 14)
            number
            ruler.frame(height: 44).contentShape(Rectangle()).highPriorityGesture(drag).accessibilityHidden(true)
                .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 30, style: .continuous)
            .fill(RadialGradient(colors: [.white.opacity(0.13), .white.opacity(0.02)], center: .center, startRadius: 0, endRadius: 120)))
        .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(.white.opacity(0.18)))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(label): \(format(value))")
        .accessibilityAdjustableAction { d in
            switch d { case .increment: commit(value + step); case .decrement: commit(value - step); default: break }
        }
        .sensoryFeedback(.selection, trigger: value) { _, _ in dragStart != nil }
    }

    @ViewBuilder private var number: some View {
        let color: Color = editing || tag == nil ? C.cream : .white.opacity(0.62)
        if let onSet {
            TextField("", text: $draft)
                .keyboardType(step < 1 ? .decimalPad : .numberPad)
                .multilineTextAlignment(.center).focused($editing)
                .ty(40, .light, cap: 1.3).monospacedDigit().foregroundStyle(color)
                .lineLimit(1).minimumScaleFactor(0.6)
                .accessibilityLabel("\(label), beírható")
                .onAppear { draft = format(value) }
                .onChange(of: value) { if !editing { draft = format(value) } }
                .onChange(of: editing) { _, now in if now { draft = format(value) } else { onSet(draft); draft = format(value) } }
                .toolbar { if editing { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Kész") { editing = false } } } }
        } else {
            Text(format(value)).ty(40, .light, cap: 1.3).monospacedDigit().foregroundStyle(color)
                .contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.6)
        }
    }

    private var ruler: some View {
        Canvas { ctx, size in
            let mid = size.width / 2, base = size.height - 6
            let half = Int(mid / pxPerStep) + 1, at = Int((value / step).rounded())
            for k in (at - half)...(at + half) {
                let v = Double(k) * step
                guard v >= range.lowerBound - step / 2, v <= range.upperBound + step / 2 else { continue }
                let x = mid + CGFloat((v - value) / step) * pxPerStep
                let major = k % majorEvery == 0, medium = !major && k % (majorEvery / 2) == 0
                let h: CGFloat = major ? 16 : (medium ? 11 : 7)
                let fade = 1 - 0.6 * Double(min(1, abs(x - mid) / mid))
                var line = Path(); line.move(to: CGPoint(x: x, y: base)); line.addLine(to: CGPoint(x: x, y: base - h))
                ctx.stroke(line, with: .color(.white.opacity((major ? 0.75 : 0.45) * fade)), lineWidth: 1)
                if major {
                    ctx.draw(Text(Self.tick(v)).font(.system(size: 9, weight: .medium, design: .monospaced)).foregroundStyle(.white.opacity(0.5 * fade)),
                             at: CGPoint(x: x, y: base - h - 7), anchor: .center)
                }
            }
            if let plan, plan != value {
                let x = mid + CGFloat((plan - value) / step) * pxPerStep
                if x >= 2, x <= size.width - 2 { ctx.fill(Path(ellipseIn: CGRect(x: x - 3, y: base + 1, width: 6, height: 6)), with: .color(C.amber)) }
            }
            ctx.fill(Path(roundedRect: CGRect(x: mid - 1.25, y: base - 22, width: 2.5, height: 24), cornerRadius: 1.25), with: .color(C.cream))
        }
        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.12),
                                     .init(color: .black, location: 0.88), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing))
    }

    static func tick(_ v: Double) -> String { v.rounded() == v ? "\(Int(v))" : String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .local)
            .onChanged { g in
                let start = dragStart ?? value
                if dragStart == nil { dragStart = start }
                commit(start - Double(g.translation.width / pxPerStep) * step)
            }
            .onEnded { _ in dragStart = nil }
    }

    private func commit(_ raw: Double) {
        let clean = ((min(range.upperBound, max(range.lowerBound, (raw / step).rounded() * step))) * 1000).rounded() / 1000
        guard clean != value else { return }
        onChange(clean)
    }
}
