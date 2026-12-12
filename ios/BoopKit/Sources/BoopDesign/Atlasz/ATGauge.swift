import SwiftUI

// The Living Atlas dial (mezo-r36n9.415, Design Handover v1.0 §05 „Precision gauges"): the app's own tick dial as a
// quiet instrument — a raised porcelain plate, a ring of fine tick marks on the same 270° arc, the lit ticks running
// from the hue's light end to its deep end, a clear centre for the number. `VKDialRing` draws this face instead of
// its glossy plate in the Living Atlas look; the number, the states, the tick arithmetic (`vkDialLitTicks`,
// `vkDialTickRange`) and VoiceOver stay its own, so a value lights exactly the ticks it lit before.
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

    var body: some View {
        ZStack {
            // 0 — the illustrated pass: the hue's own pigment pooled under the plate
            if VKLook.current.rich {
                Circle().fill(hue.strong.opacity(dark ? 0.30 : 0.20))
                    .padding(size * 0.03).blur(radius: size * 0.10).offset(y: size * 0.07)
            }
            // 1 — the raised plate
            Circle()
                .fill(LinearGradient(colors: dark ? [AT.nightRaised, AT.rgb(0x1D2F34)] : [AT.porcelain, AT.rgb(0xEDF0ED)],
                                     startPoint: .top, endPoint: .bottom))
                .shadow(color: dark ? .black.opacity(0.42) : AT.rgb(0x16292E).opacity(0.12), radius: size * 0.07, x: 0, y: size * 0.045)
            Circle().strokeBorder(LinearGradient(colors: dark ? [.white.opacity(0.16), .white.opacity(0.03)] : [.white, AT.graphite.opacity(0.09)],
                                                 startPoint: .top, endPoint: .bottom), lineWidth: 1)
            // 1b — the final pass: a second, engraved bezel line just inside the rim
            if VKLook.current.rich {
                Circle().strokeBorder((dark ? Color.white : AT.graphite).opacity(dark ? 0.07 : 0.055), lineWidth: 1).padding(size * 0.026)
            }
            // 2 — the ticks, the healthy range and the markers
            Canvas { ctx, sz in if VKLook.current.rich { drawFine(&ctx, sz) } else { draw(&ctx, sz) } }
            // 3 — the clear centre the number sits on
            Circle()
                .fill(RadialGradient(colors: dark ? [AT.rgb(0x25393E), AT.rgb(0x1E3035)] : [.white, AT.rgb(0xF6F8F6)],
                                     center: .init(x: 0.42, y: 0.32), startRadius: 2, endRadius: size * 0.40))
                .overlay(Circle().strokeBorder(dark ? Color.white.opacity(0.07) : AT.graphite.opacity(0.06), lineWidth: 1))
                .padding(size * 0.205)
        }
        .accessibilityHidden(true)
    }

    /// The final art direction pass: the same 64 ticks, lit by the same arithmetic, read as an instrument — hairline
    /// minor ticks and a longer major one at every eighth, an engraved rim with its two end stops, a fine ring inside
    /// the scale, and a bead on the rim exactly where the value stands (the first pass marked that spot only on a
    /// dial with a healthy range).
    private func drawFine(_ ctx: inout GraphicsContext, _ sz: CGSize) {
        let c = CGPoint(x: sz.width / 2, y: sz.height / 2)
        let r = sz.width / 2
        let ticks = VKDialRing.ticks
        let litCount = lit ? vkDialLitTicks(value: shown, max: max, ticks: ticks) : 0
        let ink = dark ? AT.chalk : AT.graphite
        func angle(_ t: Double) -> Double { (VKDialRing.start + VKDialRing.sweep * t) * .pi / 180 }
        func point(_ a: Double, _ f: Double) -> CGPoint { CGPoint(x: c.x + cos(a) * r * f, y: c.y + sin(a) * r * f) }
        func disc(_ at: CGPoint, _ radius: CGFloat) -> Path { Path(ellipseIn: CGRect(x: at.x - radius, y: at.y - radius, width: radius * 2, height: radius * 2)) }
        let rimAt = 0.932
        // the engraved rim the bead runs on, its end stops, and the fine ring inside the scale
        var rim = Path()
        rim.addArc(center: c, radius: r * rimAt, startAngle: .radians(angle(0)), endAngle: .radians(angle(1)), clockwise: false)
        ctx.stroke(rim, with: .color(ink.opacity(dark ? 0.20 : 0.15)), lineWidth: 0.8)
        for t in [0.0, 1.0] { ctx.fill(disc(point(angle(t), rimAt), Swift.max(1.2, sz.width * 0.012)), with: .color(ink.opacity(dark ? 0.44 : 0.36))) }
        ctx.stroke(disc(c, r * 0.628), with: .color(ink.opacity(dark ? 0.12 : 0.08)), lineWidth: 0.8)
        var glow = ctx
        glow.addFilter(.shadow(color: hue.strong.opacity(dark ? 0.55 : 0.20), radius: dark ? 3 : 1.5, x: 0, y: dark ? 0 : 0.5))
        for i in 0..<ticks {
            let t = Double(i) / Double(ticks - 1)
            let a = angle(t)
            let major = i % 8 == 0 || i == ticks - 1
            var p = Path()
            p.move(to: point(a, major ? 0.66 : 0.72))
            p.addLine(to: point(a, 0.862))
            if i < litCount {
                glow.stroke(p, with: .color(hue.light.mix(with: hue.strong, by: 0.20 + 0.80 * t)),
                            style: StrokeStyle(lineWidth: Swift.max(major ? 2.0 : 1.5, sz.width * (major ? 0.024 : 0.018)), lineCap: .round))
            } else {
                ctx.stroke(p, with: .color(ink.opacity(major ? (dark ? 0.36 : 0.30) : (dark ? 0.17 : 0.15))),
                           style: StrokeStyle(lineWidth: Swift.max(major ? 1.3 : 0.9, sz.width * (major ? 0.015 : 0.010)), lineCap: .round))
            }
        }
        if let band {
            // the healthy range: a stretch of the rim in the dial's own colour
            let range = vkDialTickRange(band: band, max: max, ticks: ticks)
            var arc = Path()
            arc.addArc(center: c, radius: r * rimAt, startAngle: .radians(angle(Double(range.lowerBound) / Double(ticks - 1))),
                       endAngle: .radians(angle(Double(range.upperBound) / Double(ticks - 1))), clockwise: false)
            ctx.stroke(arc, with: .color(hue.strong.opacity(dark ? 0.90 : 0.70)), style: StrokeStyle(lineWidth: Swift.max(2.0, sz.width * 0.024), lineCap: .round))
        }
        if over {
            // past the top: a bright bar across the arc's end
            var bar = Path()
            bar.move(to: point(angle(1), 0.62))
            bar.addLine(to: point(angle(1), 0.95))
            glow.stroke(bar, with: .color(ink), style: StrokeStyle(lineWidth: Swift.max(2.4, sz.width * 0.03), lineCap: .round))
        }
        if lit {
            // the bead: where the value stands on the rim
            let share = Swift.max(0, Swift.min(1, shown / Swift.max(max, 0.0001)))
            let at = point(angle(share), rimAt)
            let bead = Swift.max(2.6, sz.width * 0.031)
            var lifted = ctx
            lifted.addFilter(.shadow(color: (dark ? Color.black : AT.rgb(0x16292E)).opacity(dark ? 0.5 : 0.22), radius: 1.5, x: 0, y: 1))
            lifted.fill(disc(at, bead + Swift.max(1.3, sz.width * 0.013)), with: .color(dark ? AT.rgb(0x1D2F34) : .white))
            ctx.fill(disc(at, bead), with: .color(hue.strong))
            ctx.fill(disc(CGPoint(x: at.x - bead * 0.28, y: at.y - bead * 0.30), bead * 0.30), with: .color(.white.opacity(dark ? 0.35 : 0.45)))
        }
    }

    private func draw(_ ctx: inout GraphicsContext, _ sz: CGSize) {
        let c = CGPoint(x: sz.width / 2, y: sz.height / 2)
        let r = sz.width / 2
        let ticks = VKDialRing.ticks
        let litCount = lit ? vkDialLitTicks(value: shown, max: max, ticks: ticks) : 0
        let rest = dark ? AT.chalk.opacity(0.15) : AT.graphite.opacity(0.13)
        var glow = ctx
        glow.addFilter(.shadow(color: hue.strong.opacity(dark ? 0.55 : 0.22), radius: dark ? 3.5 : 2, x: 0, y: dark ? 0 : 1))
        func point(_ a: Double, _ f: Double) -> CGPoint { CGPoint(x: c.x + cos(a) * r * f, y: c.y + sin(a) * r * f) }
        for i in 0..<ticks {
            let t = Double(i) / Double(ticks - 1)
            let a = (VKDialRing.start + VKDialRing.sweep * t) * .pi / 180
            let long = i % 8 == 0
            var p = Path()
            p.move(to: point(a, long ? 0.655 : 0.69))
            p.addLine(to: point(a, 0.86))
            if i < litCount {
                glow.stroke(p, with: .color(hue.light.mix(with: hue.strong, by: 0.25 + 0.75 * t)),
                            style: StrokeStyle(lineWidth: Swift.max(1.8, sz.width * 0.024), lineCap: .round))
            } else {
                ctx.stroke(p, with: .color(rest), style: StrokeStyle(lineWidth: Swift.max(1.2, sz.width * 0.016), lineCap: .round))
            }
        }
        if let band {
            // the healthy range: a thin arc outside the ticks, and a marker at the value
            let range = vkDialTickRange(band: band, max: max, ticks: ticks)
            let a0 = (VKDialRing.start + VKDialRing.sweep * Double(range.lowerBound) / Double(ticks - 1)) * .pi / 180
            let a1 = (VKDialRing.start + VKDialRing.sweep * Double(range.upperBound) / Double(ticks - 1)) * .pi / 180
            var arc = Path()
            arc.addArc(center: c, radius: r * 0.925, startAngle: .radians(a0), endAngle: .radians(a1), clockwise: false)
            ctx.stroke(arc, with: .color(hue.strong.opacity(dark ? 0.85 : 0.62)), style: StrokeStyle(lineWidth: Swift.max(1.6, sz.width * 0.02), lineCap: .round))
            if lit {
                let share = Swift.max(0, Swift.min(1, shown / Swift.max(max, 0.0001)))
                let av = (VKDialRing.start + VKDialRing.sweep * share) * .pi / 180
                var tick = Path()
                tick.move(to: point(av, 0.88))
                tick.addLine(to: point(av, 0.965))
                ctx.stroke(tick, with: .color(dark ? AT.chalk : AT.graphite), style: StrokeStyle(lineWidth: Swift.max(1.8, sz.width * 0.022), lineCap: .round))
            }
        }
        if over {
            // past the top: a bright bar across the arc's end
            let a = (VKDialRing.start + VKDialRing.sweep) * .pi / 180
            var bar = Path()
            bar.move(to: point(a, 0.62))
            bar.addLine(to: point(a, 0.95))
            glow.stroke(bar, with: .color(dark ? AT.chalk : AT.graphite), style: StrokeStyle(lineWidth: Swift.max(2.4, sz.width * 0.03), lineCap: .round))
        }
    }
}
