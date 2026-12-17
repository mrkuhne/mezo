import SwiftUI

// Atlas · Zúzmara, round 3 (mezo-r36n9.439): the light figure. A faceless blue silhouette made of contour lines stands
// where the mountains stood; it lights up where the data speaks. The art is ours, baked by `scripts/gen-zm-figure.py`.

// MARK: - places on the body

/// A place on the figure, in head units (the figure is 8 heads tall; x from the middle line, the viewer's right is +).
public enum ZMFigureAnchor: String, CaseIterable, Sendable {
    case head, heart, chest, shoulderLeft, shoulderRight, belly, wristLeft, wristRight

    public var point: CGPoint {
        switch self {
        case .head: CGPoint(x: 0, y: 0.44)
        case .heart: CGPoint(x: 0.17, y: 2.02)
        case .chest: CGPoint(x: -0.42, y: 1.94)
        case .shoulderLeft: CGPoint(x: -0.94, y: 1.74)
        case .shoulderRight: CGPoint(x: 0.94, y: 1.74)
        case .belly: CGPoint(x: 0, y: 2.95)
        case .wristLeft: CGPoint(x: -1.41, y: 3.95)
        case .wristRight: CGPoint(x: 1.41, y: 3.95)
        }
    }
}

/// One light on the figure: where, how strong (0…1, a score or 1 for a plain mark), its colour and its size in heads.
public struct ZMFigureLight: Identifiable, Equatable, Sendable {
    public let id: String
    public let places: [ZMFigureAnchor]
    public let strength: Double
    public let color: Color
    public let size: Double
    public init(_ id: String, at places: [ZMFigureAnchor], strength: Double, color: Color, size: Double = 1) {
        self.id = id; self.places = places; self.strength = min(1, max(0, strength)); self.color = color; self.size = size
    }
}

/// How a figure stands in its frame: points per head unit, the middle line's x (0…1 of the width), the crown's y.
public struct ZMFigurePose: Equatable, Sendable {
    public var unit: CGFloat
    public var x: CGFloat
    public var top: CGFloat
    public init(unit: CGFloat, x: CGFloat = 0.5, top: CGFloat = 20) { self.unit = unit; self.x = x; self.top = top }

    /// Where a place of the body falls in a frame this wide.
    public func point(_ a: ZMFigureAnchor, width: CGFloat) -> CGPoint { point(a.point, width: width) }
    public func point(_ p: CGPoint, width: CGFloat) -> CGPoint { CGPoint(x: width * x + p.x * unit, y: top + p.y * unit) }
}

// MARK: - the figure

/// The figure itself. The inner weather lives in it (the check-in answers, as before): energy is the strength of its
/// light, mood the warmth of the glow around it, stress turns its calm contour lines into restless ones, an unclear
/// mind is a haze round the head. Only the lights breathe; under Reduce Motion nothing moves. Decorative.
public struct ZMFigure: View {
    let pose: ZMFigurePose
    let lights: [ZMFigureLight]
    let weather: ZMWeather
    /// Whether it stands before a dark sky (brighter lines, a paler body).
    let dark: Bool
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.zmWeatherLive) private var live

    public init(pose: ZMFigurePose, lights: [ZMFigureLight] = [], weather: ZMWeather? = nil, dark: Bool) {
        self.pose = pose; self.lights = lights; self.weather = weather ?? .calm; self.dark = dark
    }

    /// The art's canvas in head units (as in the generator): x −2…2, y −0.2…8.2.
    private var art: CGSize { CGSize(width: 4 * pose.unit, height: 8.4 * pose.unit) }

    private func layer(_ name: String) -> some View {
        Image("zm-figure-\(name)", bundle: .module).renderingMode(.template).resizable().frame(width: art.width, height: art.height)
    }

    /// Mood as the glow's temperature: good → a warm dawn light, poor → a cool grey-blue one.
    private var aura: Color {
        let cool = dark ? ZM.hex(0x6E93B8) : ZM.hex(0x9DB4C8)
        return ZM.hex(dark ? 0xC7B4E2 : 0xFFE2C4).mix(with: cool, by: zmRamp(weather.clouds, 0.15, 0.75))
    }

    public var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let mid = pose.point(CGPoint(x: 0, y: 4), width: w)
            let u = pose.unit
            ZStack {
                // the light around the body: its strength is energy, its warmth mood
                Circle()
                    .fill(RadialGradient(colors: [aura.opacity((dark ? 0.12 : 0.35) + (dark ? 0.34 : 0.6) * weather.sun), aura.opacity(0)],
                                         center: .center, startRadius: 0, endRadius: u * 2.6))
                    .frame(width: u * 5.2, height: u * 5.2)
                    .position(pose.point(CGPoint(x: 0, y: 1.7), width: w))
                ZStack {
                    layer("body").foregroundStyle(ZM.hex(dark ? 0x7FB2E0 : 0x3F7CAE).opacity(0.5)).blur(radius: u * 0.14)
                    layer("body").foregroundStyle(LinearGradient(
                        colors: [ZM.hex(dark ? 0x5E93C4 : 0x4E8BBC), ZM.hex(dark ? 0x2F5C86 : 0x2E6796)],
                        startPoint: .top, endPoint: .init(x: 0.5, y: 0.62)).opacity(dark ? 0.72 : 0.82))
                }
                .compositingGroup()
                .position(mid)
                ZStack {
                    layer("rim").foregroundStyle(ZM.hex(dark ? 0xDDEFFF : 0xF2F9FF).opacity(dark ? 0.85 : 0.80))
                    layer("calm").foregroundStyle(.white.opacity((dark ? 0.34 : 0.40) * (1 - restless)))
                    layer("wave").foregroundStyle(.white.opacity((dark ? 0.42 : 0.50) * restless))
                }
                .position(mid)
                if weather.fog > 0.25 { haze.position(pose.point(.head, width: w)) }
                ForEach(lights) { l in
                    ForEach(l.places, id: \.self) { a in
                        ZMFigureGlow(color: l.color, strength: l.strength, size: u * l.size, still: reduce || !live)
                            .position(pose.point(a, width: w))
                    }
                }
            }
            .animation(ZMMotion.resolve(ZMMotion.weather, reduce: reduce), value: weather)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Stress, from still lines (below 4 of 10) to fully restless ones.
    private var restless: Double { zmRamp(weather.wind, 0.3, 0.9) }

    private var haze: some View {
        let u = pose.unit
        return Ellipse()
            .fill(RadialGradient(colors: [ZM.hex(dark ? 0xAFC2D4 : 0xFFFFFF).opacity(0.75 * zmRamp(weather.fog, 0.25, 1)), .clear],
                                 center: .center, startRadius: 0, endRadius: u * 0.95))
            .frame(width: u * 2.4, height: u * 1.5)
    }
}

/// A light inside the body: a white core in a coloured halo, breathing slowly.
struct ZMFigureGlow: View {
    let color: Color
    let strength: Double
    let size: CGFloat
    let still: Bool
    @State private var swell = false

    var body: some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [color.opacity(0.25 + 0.70 * strength), color.opacity(0.10 + 0.25 * strength), color.opacity(0)],
                                         center: .center, startRadius: 0, endRadius: size * 0.75))
                .frame(width: size * 1.5, height: size * 1.5)
                .scaleEffect(swell ? 1.10 : 0.94)
            Circle().fill(RadialGradient(colors: [.white.opacity(0.35 + 0.65 * strength), .white.opacity(0)],
                                         center: .center, startRadius: 0, endRadius: size * 0.17))
                .frame(width: size * 0.36, height: size * 0.36)
        }
        .onAppear { breathe() }
        .onChange(of: still) { _, _ in breathe() }
    }

    private func breathe() {
        if still { withAnimation(.linear(duration: 0.01)) { swell = false } }
        else { withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true)) { swell = true } }
    }
}

// MARK: - the window

/// The figure's sky: the scene's own hour and the weather's light, without land, sun or moon — the figure is the light.
struct ZMFigureSky: View {
    let scene: ZMScene
    let weather: ZMWeather
    /// White words stand along the bottom: the sky sinks there into the blue hour (rose → violet → slate, never grey).
    var deep = false
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let night = scheme == .dark
        Canvas { ctx, size in
            // one night for every figure: the kit's clear blue one
            ZMSceneLook(scene: night ? .ma : scene, night: night, v: ZMWeatherVector(weather)).drawSky(&ctx, size, withLight: false)
            guard !night else { return }
            if weather.skyIsDark(night: false) {   // a night not yet over under cloud: white words need a deeper sky
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(ZM.hex(0x1F3B57, 0.50)))
            }
            guard deep else { return }
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(stops: [.init(color: ZM.hex(0xE6C3C6, 0), location: 0.26), .init(color: ZM.hex(0xD9BFCF, 0.75), location: 0.42),
                                 .init(color: ZM.hex(0x93A5CB, 0.96), location: 0.58), .init(color: ZM.hex(0x426C95), location: 0.76),
                                 .init(color: ZM.hex(0x264A6B), location: 1)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
        }
        .accessibilityHidden(true)
    }
}

/// A window tile with the figure in it: `ZMWindow`'s frame and veil, the sky, the figure, content laid over it. The
/// weather is the environment's (the selected day's), like every window's.
public struct ZMFigureWindow<Content: View>: View {
    let scene: ZMScene
    let height: CGFloat
    let pose: ZMFigurePose
    let lights: [ZMFigureLight]
    /// White words stand along the bottom edge.
    let words: Bool
    let content: Content
    @Environment(\.zmWeather) private var shared
    @Environment(\.colorScheme) private var scheme

    public init(_ scene: ZMScene, height: CGFloat, pose: ZMFigurePose, lights: [ZMFigureLight] = [], words: Bool = false,
                @ViewBuilder content: () -> Content) {
        self.scene = scene; self.height = height; self.pose = pose; self.lights = lights; self.words = words; self.content = content()
    }

    public var body: some View {
        let w = shared ?? .calm
        let shape = RoundedRectangle(cornerRadius: ZM.radius, style: .continuous)
        ZStack(alignment: .topLeading) {
            ZMFigureSky(scene: scene, weather: w, deep: words)
            ZMFigure(pose: pose, lights: lights, weather: w, dark: w.skyIsDark(night: scheme == .dark))
                // the body fades into the ground of its window
                .mask(LinearGradient(stops: [.init(color: .black, location: words ? 0.46 : 0.78), .init(color: .black.opacity(words ? 0.22 : 0), location: words ? 0.80 : 1)],
                                     startPoint: .top, endPoint: .bottom))
            content
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
        .clipShape(shape)
        .overlay { shape.strokeBorder(.white.opacity(0.18), lineWidth: 1).allowsHitTesting(false) }
        .shadow(color: ZM.milkShade, radius: 8, y: 3)
    }
}
