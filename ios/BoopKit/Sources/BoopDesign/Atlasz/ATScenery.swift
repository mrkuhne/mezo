import SwiftUI

// Living Atlas artwork layers that are drawn in code (mezo-r36n9.415, Design Handover v1.0 §06 „Layer 02 —
// contours"): an engraved landscape for a hero card, and the press feedback of a card that is one big button.
// Decorative geometry only — none of it shows a measurement. Later data-responsive art (the „Living Atlas Engine" of
// the Frontier Addendum) can drive `ATRidgeArt`'s few inputs; nothing here reads data.

/// An engraved landscape: layered ridges whose slopes are drawn with parallel hachure lines, like a map sheet.
/// Still; clipped by whatever card it sits in. Give it a fixed height and pin it to a card's lower edge.
public struct ATRidgeArt: View {
    /// Crest and hachure colour.
    var line: Color
    /// The ridges' bodies, far → near. Opaque shades, so a near ridge hides the lines of the one behind it.
    var fills: [Color]
    /// Where the farthest crest sits (0 top … 1 bottom).
    var horizon: Double
    var seed: Double

    public init(line: Color, fills: [Color], horizon: Double = 0.30, seed: Double = 0) {
        self.line = line; self.fills = fills; self.horizon = horizon; self.seed = seed
    }

    public var body: some View {
        Canvas { ctx, size in draw(&ctx, size) }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func draw(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let w = size.width, h = size.height
        guard w > 2, h > 2 else { return }
        let n = fills.count
        let steps = 72
        let gap = Swift.max(4.5, h * 0.045)
        for k in 0..<n {
            let u = n > 1 ? Double(k) / Double(n - 1) : 0
            let base = horizon + (1 - horizon) * u * 0.72
            let amp = 0.11 - 0.03 * u
            // one crest: a slope that climbs toward the trailing edge, with two slow waves on it
            func crestY(_ x: Double, squash: Double = 1) -> Double {
                let wave = amp * sin(x * 3.3 + seed + Double(k) * 1.9) + amp * 0.42 * sin(x * 7.1 + seed * 1.7 + Double(k) * 0.7)
                return (base - 0.34 * (x - 0.30) * (1 - u * 0.6) + wave * squash) * h
            }
            var crest = Path()
            for s in 0...steps {
                let x = Double(s) / Double(steps)
                let p = CGPoint(x: x * w, y: crestY(x))
                s == 0 ? crest.move(to: p) : crest.addLine(to: p)
            }
            var body = crest
            body.addLine(to: CGPoint(x: w, y: h + 2))
            body.addLine(to: CGPoint(x: 0, y: h + 2))
            body.closeSubpath()
            ctx.fill(body, with: .color(fills[k]))
            // hachures: the crest repeated down the slope, flattening and fading as it goes
            var inside = ctx
            inside.clip(to: body)
            let rows = 10
            for j in 1...rows {
                let f = Double(j) / Double(rows)
                var row = Path()
                for s in 0...steps {
                    let x = Double(s) / Double(steps)
                    let p = CGPoint(x: x * w, y: crestY(x, squash: 1 - f * 0.55) + gap * Double(j) * (1 + f * 0.35))
                    s == 0 ? row.move(to: p) : row.addLine(to: p)
                }
                inside.stroke(row, with: .color(line.opacity(0.36 * (1 - f * 0.85))), lineWidth: 0.7)
            }
            ctx.stroke(crest, with: .color(line.opacity(0.62 - 0.12 * u)), style: StrokeStyle(lineWidth: 1.0, lineCap: .round, lineJoin: .round))
        }
    }
}

/// A pale disc with a soft halo and three fine rings — a low sun or a moon in a hero card's sky. A fixed size, so it
/// stays where it is put however tall the card grows.
public struct ATDiscArt: View {
    var color: Color
    var line: Color
    public init(color: Color, line: Color) { self.color = color; self.line = line }
    public var body: some View {
        Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2), r = Swift.min(size.width, size.height) / 2 / 2.6
            func ring(_ k: Double) -> Path { Path(ellipseIn: CGRect(x: c.x - r * k, y: c.y - r * k, width: r * k * 2, height: r * k * 2)) }
            ctx.fill(ring(2.6), with: .radialGradient(Gradient(colors: [color.opacity(0.24), color.opacity(0)]), center: c,
                                                      startRadius: r * 0.7, endRadius: r * 2.6))
            for k in 1...3 {
                ctx.stroke(ring(1 + 0.34 * Double(k)), with: .color(line.opacity(0.24 - 0.055 * Double(k))), lineWidth: 0.7)
            }
            ctx.fill(ring(1), with: .linearGradient(Gradient(colors: [color.opacity(0.97), color.opacity(0.76)]),
                                                    startPoint: CGPoint(x: c.x, y: c.y - r), endPoint: CGPoint(x: c.x, y: c.y + r)))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The press of a card that is one big button: it sinks a hair and dims, then springs back (120–220 ms). Opacity
/// only under Reduce Motion.
public struct ATPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(.easeOut(duration: configuration.isPressed ? 0.12 : 0.2), value: configuration.isPressed)
    }
}

/// Whether slow decorative motion may run right now: not under Reduce Motion, not in Low Power Mode, only while
/// the view is on screen, and not while its page is being scrolled (`atCalmWhileScrolling`). A view asks with
/// `.atLivelyMotion { on in … }`.
struct ATLively: ViewModifier {
    let report: (Bool) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.atPageMoving) private var pageMoving
    @State private var visible = false
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    func body(content: Content) -> some View {
        content
            .onScrollVisibilityChange(threshold: 0.05) { visible = $0; push() }
            .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange).receive(on: RunLoop.main)) { _ in
                lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled; push()
            }
            .onChange(of: reduceMotion) { _, _ in push() }
            .onChange(of: pageMoving) { _, _ in push() }
            .onAppear { push() }
    }
    private func push() { report(visible && !lowPower && !reduceMotion && !pageMoving) }
}

extension EnvironmentValues {
    /// The page under a decoration is being scrolled right now (set by `atCalmWhileScrolling`).
    @Entry var atPageMoving: Bool = false
}

/// A drawing that redraws itself under a moving page costs frames (mezo-r36n9.415, the scroll probe: the flowing
/// lines and Boop's breathing mark were the page's slow frames). So while the page moves they hold still.
struct ATScrollCalm: ViewModifier {
    @State private var moving = false
    func body(content: Content) -> some View {
        content
            .onScrollPhaseChange { _, phase in moving = phase.isScrolling }
            .environment(\.atPageMoving, moving)
    }
}

/// A clock for slow decorative motion: it stands still while the drawing may not move and carries on from the same
/// moment afterwards, so a pause never shows as a jump.
struct ATMotionClock {
    private var gathered: TimeInterval = 0
    private var since: Date?
    var running: Bool { since != nil }
    mutating func set(running: Bool, at now: Date = Date()) {
        if running {
            if since == nil { since = now }
        } else if let s = since {
            gathered += max(0, now.timeIntervalSince(s))
            since = nil
        }
    }
    func time(at now: Date) -> TimeInterval { gathered + (since.map { max(0, now.timeIntervalSince($0)) } ?? 0) }
}

extension View {
    /// Reports whether decorative motion may run (on screen, no Reduce Motion, no Low Power Mode, page at rest).
    public func atLivelyMotion(_ report: @escaping (Bool) -> Void) -> some View { modifier(ATLively(report: report)) }
    /// On a page's scroll view: the slow decorations inside hold still while the page moves, and carry on from the
    /// same moment when it comes to rest.
    public func atCalmWhileScrolling() -> some View { modifier(ATScrollCalm()) }
}
