import SwiftUI

// The Living Atlas dial (mezo-r36n9.415): a layered, dimensional radial gauge — a raised plate, a groove, a thick
// glossy arc running from the hue's light end to its deep end, and a dished centre for the number. `VKDialRing`
// draws this face instead of its tick dial in the Atlas looks; the number, states and VoiceOver stay its own.
struct ATDialFace: View, @preconcurrency Animatable {
    var shown: Double
    let max: Double
    let hue: VKHue
    let band: ClosedRange<Double>?
    let lit: Bool
    var over = false
    let size: CGFloat
    let dark: Bool

    var animatableData: Double {
        get { shown }
        set { shown = newValue }
    }

    static let start = 135.0
    static let sweep = 270.0

    var body: some View {
        let w = size * 0.128                 // the arc's thickness
        let inset = size * 0.07              // plate edge → groove
        let share = lit && max > 0 ? Swift.max(0, Swift.min(1, shown / max)) : 0
        let living = VKLook.current.living
        ZStack {
            // 1 — the raised plate
            Circle()
                .fill(LinearGradient(colors: dark ? [AT.rgb(0x243035), AT.rgb(0x141B1F)] : [.white, AT.rgb(0xECEFEC)],
                                     startPoint: .top, endPoint: .bottom))
                .shadow(color: dark ? .black.opacity(0.55) : AT.rgb(0x16292E).opacity(0.17), radius: size * 0.075, x: 0, y: size * 0.05)
            Circle().strokeBorder(LinearGradient(colors: dark ? [.white.opacity(0.20), .white.opacity(0.02)] : [.white, AT.graphite.opacity(0.08)],
                                                 startPoint: .top, endPoint: .bottom), lineWidth: 1)
            // 2 — the groove the arc runs in
            groove.stroke(dark ? Color.black.opacity(0.42) : AT.rgb(0xDDE2DF), style: StrokeStyle(lineWidth: w, lineCap: .round))
                .padding(inset + w / 2)
            groove.stroke(LinearGradient(colors: [.black.opacity(dark ? 0.35 : 0.10), .clear, .white.opacity(dark ? 0.06 : 0.75)],
                                         startPoint: .top, endPoint: .bottom),
                          style: StrokeStyle(lineWidth: w, lineCap: .round))
                .padding(inset + w / 2)
                .blendMode(dark ? .normal : .multiply).opacity(dark ? 1 : 0.55)
            // the healthy range: a thin arc on the outer edge
            if let band, max > 0 {
                Circle().trim(from: 0.75 * Swift.max(0, Swift.min(1, band.lowerBound / max)), to: 0.75 * Swift.max(0, Swift.min(1, band.upperBound / max)))
                    .stroke(hue.strong.opacity(0.55), style: StrokeStyle(lineWidth: Swift.max(1.5, size * 0.018), lineCap: .round))
                    .rotationEffect(.degrees(Self.start))
                    .padding(inset * 0.42)
            }
            // 3 — the value
            if share > 0.004 {
                Circle().trim(from: 0, to: 0.75 * share)
                    .stroke(AngularGradient(colors: [hue.light, hue.strong], center: .center,
                                            startAngle: .degrees(0), endAngle: .degrees(Self.sweep * share)),
                            style: StrokeStyle(lineWidth: w, lineCap: .round))
                    .rotationEffect(.degrees(Self.start))
                    .padding(inset + w / 2)
                    .shadow(color: hue.strong.opacity(dark ? (living ? 0.75 : 0.5) : (living ? 0.45 : 0.28)), radius: size * (living ? 0.06 : 0.035), x: 0, y: size * 0.012)
                // the gloss: a soft light line along the arc's upper inner edge
                Circle().trim(from: 0, to: 0.75 * share)
                    .stroke(Color.white.opacity(dark ? 0.26 : 0.50), style: StrokeStyle(lineWidth: w * 0.20, lineCap: .round))
                    .rotationEffect(.degrees(Self.start))
                    .padding(inset + w * 0.24)
                    .blur(radius: size * 0.006)
                if over {
                    Circle().fill(hue.light).frame(width: w * 0.55, height: w * 0.55)
                        .offset(y: -(size / 2 - inset - w / 2))
                        .rotationEffect(.degrees(Self.start + Self.sweep + 14 + 90))
                }
            }
            // 4 — the dished centre
            Circle()
                .fill(RadialGradient(colors: dark ? [AT.rgb(0x1E282D), AT.rgb(0x12191C)] : [.white, AT.rgb(0xF1F3F0)],
                                     center: .init(x: 0.42, y: 0.32), startRadius: 2, endRadius: size * 0.42))
                .padding(inset + w + size * 0.04)
            Circle().strokeBorder(dark ? Color.white.opacity(0.07) : AT.graphite.opacity(0.07), lineWidth: 1)
                .padding(inset + w + size * 0.04)
        }
        .accessibilityHidden(true)
    }

    /// The whole 270° groove, from the lower left.
    private var groove: some Shape { Circle().trim(from: 0, to: 0.75).rotation(.degrees(Self.start)) }
}
