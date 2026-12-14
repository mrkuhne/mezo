import SwiftUI

/// **The medallion** — Rosé's jewel. Every icon that matters sits on a small coin: copper for the thing you act on,
/// pearl for a quiet fact, teal for the one cool accent, or a hue for a measured value.
public struct RZMedal: View {
    public enum Style: Sendable, Equatable { case copper, pearl, teal, cocoa, hue(Color) }
    let symbol: String
    let size: CGFloat
    let style: Style
    /// A filled or circled system glyph as its plain line form — a coin already is the circle and the fill.
    public static func line(_ symbol: String) -> String {
        symbol.replacingOccurrences(of: ".circle.fill", with: "").replacingOccurrences(of: ".fill", with: "")
            .replacingOccurrences(of: ".circle", with: "")
    }
    public init(_ symbol: String, size: CGFloat = 40, style: Style = .copper) {
        self.symbol = symbol; self.size = size; self.style = style
    }
    public var body: some View {
        ZStack {
            Circle().fill(face)
            // the struck rim: a light edge on top, a darker one below
            Circle().strokeBorder(LinearGradient(colors: [.white.opacity(style == .pearl ? 0.9 : 0.55), .white.opacity(0), .black.opacity(style == .pearl ? 0.05 : 0.16)],
                                                 startPoint: .top, endPoint: .bottom), lineWidth: max(1, size * 0.04))
            Circle().strokeBorder(inner, lineWidth: style == .cocoa ? 1.1 : 0.7).padding(size * 0.09)
            if style == .cocoa {
                // the gloss of a polished stone: a soft highlight across the upper half
                Ellipse().fill(LinearGradient(colors: [.white.opacity(0.28), .white.opacity(0)], startPoint: .top, endPoint: .bottom))
                    .frame(width: size * 0.66, height: size * 0.36).offset(y: -size * 0.2)
            }
            Image(systemName: symbol).font(.system(size: size * 0.42, weight: .medium)).foregroundStyle(ink)
        }
        .frame(width: size, height: size)
        .shadow(color: RZ.glassShadow.opacity(0.9), radius: size * 0.10, x: 0, y: size * 0.07)
        .accessibilityHidden(true)
    }
    private var face: AnyShapeStyle {
        switch style {
        case .copper: AnyShapeStyle(RZ.metal)
        case .pearl: AnyShapeStyle(LinearGradient(colors: [Color.vk(.white.opacity(0.16), light: .white), Color.vk(.white.opacity(0.07), light: Color(hex: 0xF6E9E3))],
                                                  startPoint: .top, endPoint: .bottom))
        case .teal: AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x3C7C8C), Color(hex: 0x1F4A5C)], startPoint: .topLeading, endPoint: .bottomTrailing))
        case .cocoa: AnyShapeStyle(RZ.cocoa)
        case .hue(let c): AnyShapeStyle(c.opacity(0.16))
        }
    }
    private var inner: Color {
        switch style {
        case .copper, .teal: .white.opacity(0.30)
        case .cocoa: Color(hex: 0xE2B08A).opacity(0.55)
        case .pearl: RZ.copper.opacity(0.28)
        case .hue(let c): c.opacity(0.35)
        }
    }
    private var ink: Color {
        switch style {
        case .copper, .teal, .cocoa: RZ.onMetal
        case .pearl: RZ.copperText
        case .hue(let c): c
        }
    }
}

/// **The Atlas mark** — a meridian coin: a small globe of three meridians and an equator, tilted like the Earth,
/// struck in copper line. Ours; drawn in code so it stays sharp at every size and in both looks.
public struct RZEmblem: View {
    let size: CGFloat
    var filled: Bool
    public init(size: CGFloat = 26, filled: Bool = false) { self.size = size; self.filled = filled }
    public var body: some View {
        ZStack {
            if filled { Circle().fill(RZ.metal) }
            RZMeridians().stroke(filled ? AnyShapeStyle(RZ.onMetal) : AnyShapeStyle(RZ.metal),
                                 style: StrokeStyle(lineWidth: max(1, size * 0.055), lineCap: .round))
                .padding(filled ? size * 0.2 : size * 0.04)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// **Atlas's face** — the mark struck on a copper coin with a soft halo. While Atlas is thinking the globe turns
/// slowly: the one looping motion in the system, and only while something is really happening. Still under
/// Reduce Motion.
public struct RZAtlasCoin: View {
    let size: CGFloat
    var thinking: Bool
    @State private var turning = false
    @Environment(\.accessibilityReduceMotion) private var still
    public init(size: CGFloat = 28, thinking: Bool = false) { self.size = size; self.thinking = thinking }
    public var body: some View {
        ZStack {
            Circle().fill(RZ.copper.opacity(0.26)).blur(radius: size * 0.22).frame(width: size * 1.22, height: size * 1.22)
            Circle().fill(RZ.metal)
            Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0.04)], startPoint: .top, endPoint: .bottom),
                                  lineWidth: max(0.8, size * 0.03))
            RZMeridians().stroke(RZ.onMetal, style: StrokeStyle(lineWidth: max(1, size * 0.05), lineCap: .round))
                .padding(size * 0.2)
                .rotationEffect(.degrees(turning ? 360 : 0))
                .animation(turning ? .linear(duration: 3.2).repeatForever(autoreverses: false) : .default, value: turning)
        }
        .frame(width: size, height: size)
        .onChange(of: thinking, initial: true) { _, t in turning = t && !still }
        .accessibilityHidden(true)
    }
}

/// The globe's lines: the outer circle, two meridian ellipses and the equator, tilted 23°.
public struct RZMeridians: Shape {
    public init() {}
    public func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2
        let c = CGPoint(x: rect.midX, y: rect.midY)
        var p = Path()
        p.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
        p.addEllipse(in: CGRect(x: c.x - r * 0.56, y: c.y - r, width: r * 1.12, height: 2 * r))
        p.move(to: CGPoint(x: c.x, y: c.y - r)); p.addLine(to: CGPoint(x: c.x, y: c.y + r))
        p.move(to: CGPoint(x: c.x - r, y: c.y)); p.addLine(to: CGPoint(x: c.x + r, y: c.y))
        return p.applying(CGAffineTransform(translationX: -c.x, y: -c.y).concatenating(CGAffineTransform(rotationAngle: -.pi * 23 / 180))
            .concatenating(CGAffineTransform(translationX: c.x, y: c.y)))
    }
}

/// An arc of a circle that animates its end (a gauge's value, a target band).
public struct RZArc: Shape {
    var from: Double
    var to: Double
    public init(from: Double = 0, to: Double) { self.from = from; self.to = to }
    public var animatableData: AnimatablePair<Double, Double> {
        get { .init(from, to) }
        set { from = newValue.first; to = newValue.second }
    }
    /// 270° sweep, opening at the bottom.
    public func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2
        let start = 135.0, sweep = 270.0
        var p = Path()
        p.addArc(center: CGPoint(x: rect.midX, y: rect.midY), radius: r,
                 startAngle: .degrees(start + sweep * max(0, min(1, from))), endAngle: .degrees(start + sweep * max(0, min(1, to))), clockwise: false)
        return p
    }
}

/// **The gauge medallion** — a value struck on a pearl coin: a 270° arc in the value's hue with a bright bead at its
/// end, the number in the middle, an optional target band outside the arc. It fills when it first appears and
/// glides when the value changes; with Reduce Motion it simply shows the value.
public struct RZGaugeMedal: View {
    /// 0…1; nil = no data (an empty track and a dash).
    let value: Double?
    let text: String
    var unit: String?
    var hue: Color
    var hue2: Color?
    /// The target band on the same 0…1 scale.
    var band: ClosedRange<Double>?
    var size: CGFloat
    @State private var shown: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(value: Double?, text: String, unit: String? = nil, hue: Color, hue2: Color? = nil,
                band: ClosedRange<Double>? = nil, size: CGFloat = 104) {
        self.value = value; self.text = text; self.unit = unit; self.hue = hue; self.hue2 = hue2; self.band = band; self.size = size
    }

    public var body: some View {
        let stroke = max(5, size * 0.07)
        let jewel = size >= 150
        ZStack {
            // the coin's face: pearl, or rose gold for the one big value of a page
            Circle().fill(jewel ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xF3D2BC), Color(hex: 0xD99B76), Color(hex: 0xB0694A)],
                                                                startPoint: .topLeading, endPoint: .bottomTrailing))
                                : AnyShapeStyle(LinearGradient(colors: [Color.vk(.white.opacity(0.14), light: .white), Color.vk(.white.opacity(0.05), light: Color(hex: 0xF7E7E0))],
                                                               startPoint: .top, endPoint: .bottom)))
                .padding(stroke * 1.7)
                .shadow(color: RZ.glassShadow.opacity(1.2), radius: size * 0.09, x: 0, y: size * 0.06)
            if jewel {
                Ellipse().fill(LinearGradient(colors: [.white.opacity(0.38), .white.opacity(0)], startPoint: .top, endPoint: .bottom))
                    .frame(width: size * 0.5, height: size * 0.26).offset(y: -size * 0.2)
                Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1).padding(stroke * 1.7 + size * 0.05)
            }
            Circle().strokeBorder(RZ.metalLine, lineWidth: jewel ? 2.4 : 1.4).padding(stroke * 1.7)
            if let band {
                RZArc(from: band.lowerBound, to: band.upperBound).stroke(RZ.copper.opacity(0.38), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                    .padding(-1)
            }
            RZArc(to: 1).stroke(RZ.well, style: StrokeStyle(lineWidth: stroke, lineCap: .round)).padding(stroke * 0.5 + 3)
            if value != nil {
                RZArc(to: shown).stroke(LinearGradient(colors: [Color(hex: 0xE9BC9A), Color(hex: 0xB5704A), Color(hex: 0x5A2E1F)],
                                                       startPoint: .bottomLeading, endPoint: .topTrailing),
                                        style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                    .padding(stroke * 0.5 + 3)
                bead(stroke: stroke)
            }
            VStack(spacing: 0) {
                Text(text).font(RZType.number(size * 0.31)).foregroundStyle(jewel ? RZ.onMetal : RZ.ink).contentTransition(.numericText())
                    .minimumScaleFactor(0.6).lineLimit(1)
                if let unit {
                    Text(unit).font(.system(size: max(9, size * 0.085), weight: .semibold)).textCase(.uppercase).tracking(1)
                        .foregroundStyle(jewel ? RZ.onMetal.opacity(0.85) : RZ.copperText)
                }
            }
            .padding(.horizontal, stroke * 2.8)
        }
        .frame(width: size, height: size)
        .onAppear { set(value ?? 0, first: true) }
        .onChange(of: value) { _, v in set(v ?? 0, first: false) }
        .accessibilityHidden(true)
    }

    private func bead(stroke: CGFloat) -> some View {
        GeometryReader { geo in
            let r = min(geo.size.width, geo.size.height) / 2 - (stroke * 0.5 + 3)
            let a = Angle.degrees(135 + 270 * max(0, min(1, shown))).radians
            // the bead carries the value's own colour — the one hint of meaning on a monochrome jewel
            Circle().fill(.white).frame(width: stroke * 0.62, height: stroke * 0.62)
                .overlay(Circle().fill(hue).padding(stroke * 0.16))
                .shadow(color: hue.opacity(0.7), radius: 3)
                .position(x: geo.size.width / 2 + CGFloat(cos(a)) * r, y: geo.size.height / 2 + CGFloat(sin(a)) * r)
        }
    }

    private func set(_ v: Double, first: Bool) {
        if reduceMotion { shown = v } else { withAnimation(first ? RZMotion.gauge.delay(0.15) : RZMotion.component) { shown = v } }
    }
}

/// A thin progress line with a bead — the row-sized sibling of the gauge medallion (a macro, a goal, a day's share).
public struct RZMeter: View {
    let value: Double
    var hue: Color
    var height: CGFloat
    /// The target band (fractions of the track), drawn as a copper-rimmed segment under the fill: the measure
    /// („mérce") the value is read against, so the page need not spell it out.
    var band: ClosedRange<Double>?
    public init(value: Double, hue: Color = RZ.copper, height: CGFloat = 6, band: ClosedRange<Double>? = nil) {
        self.value = value; self.hue = hue; self.height = height; self.band = band
    }
    public var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(RZ.well)
                if let band {
                    let lo = max(0, min(1, band.lowerBound)), hi = max(lo, min(1, band.upperBound))
                    Capsule().fill(RZ.copper.opacity(0.22))
                        .overlay(Capsule().strokeBorder(RZ.copper.opacity(0.55), lineWidth: 1))
                        .frame(width: max(height, geo.size.width * (hi - lo)))
                        .offset(x: geo.size.width * lo)
                }
                Capsule().fill(LinearGradient(colors: [hue.opacity(0.55), hue], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(height, geo.size.width * max(0, min(1, value))))
            }
        }
        .frame(height: height)
        .rzAnimation(RZMotion.component, value: value)
        .accessibilityHidden(true)
    }
}
