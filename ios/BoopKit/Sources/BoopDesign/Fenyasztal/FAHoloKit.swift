import SwiftUI

// ATLAS · Fényasztal, second round (mezo-r36n9.434): **the hologram is the instrument.** The first round put a
// picture in a ring and the numbers in boxes beside it; here each page projects its own function — the day as a
// 24-hour dial, the plate inside its macro orbits, the four check-ins on the day's arc, the week's load on the body,
// the body itself scanned — and the numbers hang off it on leader lines. Everything is drawn; the only pictures are
// the plate and the figure, used as light masks. Motion runs at 30 fps and stops when the page is hidden, the app is
// in the background, or Reduce Motion is on.

// MARK: - Callouts on leader lines

/// One number hanging off the hologram: a label, the value, an optional bar and caption, and the point on the
/// hologram its leader line lands on (in the stage's centre square, 0…1).
public struct FACallout: Identifiable {
    public let id: String
    public var title: String
    public var value: String?
    public var unit: String?
    public var caption: String?
    /// A small symbol before the caption (a trend arrow, a moon) — says with a shape what a word would.
    public var glyph: String?
    public var tone: FATone
    public var fraction: Double?
    /// The zone the bar should sit in, drawn on the bar instead of a written goal.
    public var band: ClosedRange<Double>?
    public var anchor: UnitPoint
    public var hint: String?
    /// What the screen no longer writes but VoiceOver still says („jó formában", „mai cél 20–40 %").
    public var voice: String?
    /// The zoom-transition source id of the page it opens (`vkZoomSource`), so the detail grows out of the callout.
    public var zoom: AnyHashable?
    public var action: (() -> Void)?
    public init(_ id: String, title: String, value: String?, unit: String? = nil, caption: String? = nil,
                glyph: String? = nil, tone: FATone = .normal, fraction: Double? = nil, band: ClosedRange<Double>? = nil,
                anchor: UnitPoint, hint: String? = nil, voice: String? = nil,
                zoom: AnyHashable? = nil, action: (() -> Void)? = nil) {
        self.id = id; self.title = title; self.value = value; self.unit = unit; self.caption = caption
        self.glyph = glyph; self.tone = tone; self.fraction = fraction; self.band = band; self.anchor = anchor
        self.hint = hint; self.voice = voice; self.zoom = zoom; self.action = action
    }
}

struct FAPortKey: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] { [:] }
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

/// The top of every main page: the plinth projecting the page's instrument in the middle, its callouts in a column
/// on each side, joined to it by leader lines that draw themselves in. At the accessibility text sizes the callouts
/// go under the instrument, full width, without lines.
public struct FAHoloStage<Center: View>: View {
    let left: [FACallout]
    let right: [FACallout]
    var height: CGFloat
    var waiting: Bool
    let center: Center
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn = false

    public static var column: CGFloat { 100 }

    public init(left: [FACallout], right: [FACallout], height: CGFloat = 300, waiting: Bool = false,
                @ViewBuilder center: () -> Center) {
        self.left = left; self.right = right; self.height = height; self.waiting = waiting; self.center = center()
    }

    public var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: 10) {
                projection.frame(height: 250)
                ForEach(left + right) { FACalloutView(c: $0, waiting: waiting) }
            }
        } else {
            HStack(spacing: 4) {
                column(left).frame(width: Self.column)
                projection.frame(maxWidth: .infinity)
                column(right).frame(width: Self.column)
            }
            .frame(height: height)
            .overlayPreferenceValue(FAPortKey.self) { ports in
                GeometryReader { geo in leaders(ports, geo) }.allowsHitTesting(false)
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .onAppear {
                guard !drawn else { return }
                if reduceMotion { drawn = true } else { withAnimation(FAMotion.gauge.delay(0.2)) { drawn = true } }
            }
        }
    }

    private func column(_ items: [FACallout]) -> some View {
        VStack(spacing: 0) {
            ForEach(items) { c in
                Spacer(minLength: 4)
                FACalloutView(c: c, waiting: waiting)
                    .anchorPreference(key: FAPortKey.self, value: .bounds) { [c.id: $0] }
            }
            Spacer(minLength: 4)
        }
    }

    /// The plinth, the cone of light it throws up, and the instrument standing in it.
    private var projection: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let pw = min(w * 1.08, 300), ph = pw * 0.30
            let plinthTop = h - ph
            let holoBottom = plinthTop + ph * 0.36
            let s = min(w * 0.98, holoBottom - 6)
            ZStack {
                FAPlinth().frame(width: pw, height: ph).position(x: w / 2, y: h - ph / 2)
                FAProjectionCone(bottomWidth: pw * 0.46, topWidth: s * 0.96)
                    .frame(width: s, height: s)
                    .position(x: w / 2, y: holoBottom - s / 2)
                // the anchor goes on the square itself, before `position` widens the frame to the whole stage
                center.frame(width: s, height: s)
                    .anchorPreference(key: FAPortKey.self, value: .bounds) { ["__centre": $0] }
                    .position(x: w / 2, y: holoBottom - s / 2)
            }
        }
    }

    private func leaders(_ ports: [String: Anchor<CGRect>], _ geo: GeometryProxy) -> some View {
        let square = ports["__centre"].map { geo[$0] } ?? .zero
        let lines: [(id: String, from: CGPoint, elbow: CGPoint, to: CGPoint)] =
            left.compactMap { c in
                guard let a = ports[c.id] else { return nil }
                let r = geo[a]
                return (c.id, CGPoint(x: r.maxX, y: r.midY), CGPoint(x: r.maxX + 9, y: r.midY), point(c.anchor, in: square))
            } + right.compactMap { c in
                guard let a = ports[c.id] else { return nil }
                let r = geo[a]
                return (c.id, CGPoint(x: r.minX, y: r.midY), CGPoint(x: r.minX - 9, y: r.midY), point(c.anchor, in: square))
            }
        return ZStack {
            ForEach(lines, id: \.id) { l in
                FALeader(from: l.from, elbow: l.elbow, to: l.to)
                    .trim(from: 0, to: drawn ? 1 : 0)
                    .stroke(FA.lineStrong.opacity(0.55), style: StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round))
                Circle().fill(FA.glow(0.35)).frame(width: 12, height: 12).position(l.to).opacity(drawn ? 1 : 0)
                Circle().fill(FA.lightHi).frame(width: 4.5, height: 4.5).position(l.to).opacity(drawn ? 1 : 0)
                Rectangle().fill(FA.lineStrong).frame(width: 3, height: 3).position(l.from)
            }
        }
    }

    private func point(_ u: UnitPoint, in r: CGRect) -> CGPoint {
        CGPoint(x: r.minX + u.x * r.width, y: r.minY + u.y * r.height)
    }
}

struct FALeader: Shape {
    var from: CGPoint, elbow: CGPoint, to: CGPoint
    func path(in _: CGRect) -> Path {
        var p = Path()
        p.move(to: from); p.addLine(to: elbow); p.addLine(to: to)
        return p
    }
}

/// The faint cone of light between the plinth's lit disc and the instrument.
struct FAProjectionCone: View {
    let bottomWidth: CGFloat
    let topWidth: CGFloat
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            Path { p in
                p.move(to: CGPoint(x: (w - topWidth) / 2, y: 0))
                p.addLine(to: CGPoint(x: (w + topWidth) / 2, y: 0))
                p.addLine(to: CGPoint(x: (w + bottomWidth) / 2, y: h))
                p.addLine(to: CGPoint(x: (w - bottomWidth) / 2, y: h))
                p.closeSubpath()
            }
            .fill(LinearGradient(colors: [.clear, FA.glow(scheme == .dark ? 0.10 : 0.16), FA.glow(scheme == .dark ? 0.22 : 0.28)],
                                 startPoint: .top, endPoint: .bottom))
        }
        .accessibilityHidden(true)
    }
}

/// One callout: label, value with unit, an optional bar, a caption; a button when it opens something.
struct FACalloutView: View {
    let c: FACallout
    let waiting: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let action = c.action {
            if let zoom = c.zoom {
                Button { FAHaptics.tap(); action() } label: { face }
                    .buttonStyle(FAPressStyle())
                    .vkZoomSource(zoom, radius: 10)
                    .accessibilityHint(c.hint ?? "Megnyitja")
            } else {
                Button { FAHaptics.tap(); action() } label: { face }
                    .buttonStyle(FAPressStyle())
                    .accessibilityHint(c.hint ?? "Megnyitja")
            }
        } else {
            face
        }
    }

    private var valueColor: Color {
        if c.value == nil { return FA.ink3 }
        return c.tone == .normal || c.tone == .nodata ? FA.ink : c.tone.color
    }

    private var face: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text(c.title.uppercased()).font(FAFont.micro).tracking(0.9).foregroundStyle(FA.ink2)
                    .lineLimit(1).minimumScaleFactor(0.65)
                if c.action != nil {
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.system(size: 8, weight: .semibold)).foregroundStyle(FA.light)
                        .accessibilityHidden(true)
                }
            }
            if waiting {
                RoundedRectangle(cornerRadius: 2).fill(FA.track).frame(width: 52, height: 16).faShimmer().padding(.vertical, 3)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(c.value ?? "–").font(FAFont.num(24, .light, relativeTo: .title2)).monospacedDigit()
                        .foregroundStyle(valueColor).lineLimit(1).minimumScaleFactor(0.55)
                        .contentTransition(.numericText())
                        .shadow(color: scheme == .dark ? valueColor.opacity(0.55) : .clear, radius: 6)
                    if let unit = c.unit, c.value != nil {
                        Text(unit).font(FAFont.micro).foregroundStyle(FA.ink2).lineLimit(1)
                    }
                }
            }
            if let f = c.fraction, !waiting {
                FAProgress(max(0, min(f, 1)), band: c.band, tone: c.tone == .nodata ? .normal : c.tone, height: 3)
                    .padding(.vertical, 1)
            }
            if !waiting, c.caption != nil || c.glyph != nil {
                HStack(spacing: 3) {
                    if let glyph = c.glyph {
                        Image(systemName: glyph).font(.system(size: 9, weight: .bold)).accessibilityHidden(true)
                    }
                    if let caption = c.caption {
                        Text(caption).font(.custom(Lagy.manropeFamily, size: 10, relativeTo: .caption2).weight(.medium))
                            .lineLimit(2).minimumScaleFactor(0.85).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .foregroundStyle(c.tone == .normal || c.tone == .nodata ? FA.ink2 : c.tone.color)
            }
        }
        .padding(.horizontal, 9).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { FAPanelBackground(radius: 10, style: .quiet) }
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(waiting ? "\(c.title), töltöm"
                                    : [c.title, c.value.map { v in [v, c.unit].compactMap { $0 }.joined(separator: " ") }, c.caption,
                                       c.voice]
                                        .compactMap { $0 }.joined(separator: ", "))
    }
}

// MARK: - Ma: the 24-hour dial

/// A moment of the day on the dial: done (lit) or still ahead (hollow).
public struct FADialEvent: Identifiable, Sendable {
    public let id: String
    public var minute: Int
    public var done: Bool
    public init(_ id: String, minute: Int, done: Bool) { self.id = id; self.minute = minute; self.done = done }
}

/// One of the inner score rings: how full, the band it should sit in, its tone.
public struct FADialRing: Sendable {
    public var fraction: Double?
    public var band: ClosedRange<Double>?
    public var tone: FATone
    public init(_ fraction: Double?, band: ClosedRange<Double>? = nil, tone: FATone = .normal) {
        self.fraction = fraction; self.band = band; self.tone = tone
    }
}

/// **Ma** as an instrument: the whole day on a 24-hour dial — midnight at the bottom, noon at the top, the morning
/// on the left — with the night's sleep as a band, the day's moments as points, the time gone lit up to the "now"
/// marker, the three daily scores as rings inside, and the next thing in the middle.
public struct FADayDial: View {
    let now: Int?
    let events: [FADialEvent]
    let sleep: (from: Int, to: Int)?
    let rings: [FADialRing]
    let kicker: String
    let value: String
    let caption: String?
    var paused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.faStill) private var still

    /// `now` = minute of the day (nil for a past day: the whole day is behind). `sleep` minutes may wrap midnight.
    public init(now: Int?, events: [FADialEvent], sleep: (from: Int, to: Int)? = nil, rings: [FADialRing],
                kicker: String, value: String, caption: String? = nil, paused: Bool = false) {
        self.now = now; self.events = events; self.sleep = sleep; self.rings = rings
        self.kicker = kicker; self.value = value; self.caption = caption; self.paused = paused
    }

    static let outer: CGFloat = 0.485
    static func ringRadius(_ i: Int) -> CGFloat { 0.335 - 0.058 * CGFloat(i) }

    /// Where a leader line meets ring `i` at a clock angle (0° = top, 90° = right), in the dial's square.
    public static func ringPoint(_ i: Int, degrees: Double) -> UnitPoint {
        let r = ringRadius(i), a = degrees * .pi / 180
        return UnitPoint(x: 0.5 + r * sin(a), y: 0.5 - r * cos(a))
    }

    /// Where a minute of the day sits on the outer track.
    public static func minutePoint(_ minute: Int) -> UnitPoint {
        let a = Double.pi / 2 + Double(minute) / 1440 * 2 * .pi, r = outer - 0.045
        return UnitPoint(x: 0.5 + r * cos(a), y: 0.5 + r * sin(a))
    }

    public var body: some View {
        ZStack {
            Canvas { ctx, size in draw(&ctx, size) }
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: paused || reduceMotion || still || now == nil)) { tl in
                Canvas { ctx, size in
                    guard let now else { return }
                    let s = min(size.width, size.height), c = CGPoint(x: size.width / 2, y: size.height / 2)
                    let beat = reduceMotion ? 0.5 : (sin(tl.date.timeIntervalSinceReferenceDate * 2.4) + 1) / 2
                    let p = Self.minutePoint(now)
                    let pt = CGPoint(x: c.x + (p.x - 0.5) * s, y: c.y + (p.y - 0.5) * s)
                    let halo = 7 + 5 * beat
                    ctx.fill(Path(ellipseIn: CGRect(x: pt.x - halo, y: pt.y - halo, width: halo * 2, height: halo * 2)),
                             with: .color(FA.light.opacity(0.18 + 0.14 * (1 - beat))))
                    ctx.fill(Path(ellipseIn: CGRect(x: pt.x - 4, y: pt.y - 4, width: 8, height: 8)), with: .color(FA.lightHi))
                }
            }
            GeometryReader { geo in
                // the centre text stays inside the innermost ring
                let inner = min(geo.size.width, geo.size.height) * 2 * (Self.ringRadius(2) - 0.03)
                VStack(spacing: 1) {
                    Text(kicker.uppercased()).font(FAFont.micro).tracking(1.1).foregroundStyle(FA.ink2).lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(value).font(FAFont.num(24, .light, relativeTo: .title)).monospacedDigit().foregroundStyle(FA.ink)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    if let caption {
                        Text(caption).font(.custom(Lagy.outfitFamily, size: 10.5, relativeTo: .caption).weight(.medium))
                            .foregroundStyle(FA.light).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.7)
                    }
                }
                .frame(width: inner)
                .position(x: geo.size.width / 2, y: geo.size.height / 2)
            }
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A nap órája. \(kicker): \(value)\(caption.map { ", \($0)" } ?? ""). "
                            + "\(events.filter(\.done).count) pont kész, \(events.filter { !$0.done }.count) még hátravan.")
    }

    private func draw(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let s = min(size.width, size.height), c = CGPoint(x: size.width / 2, y: size.height / 2)
        let R = Self.outer * s, track = R - 0.045 * s
        func angle(_ m: Int) -> Double { .pi / 2 + Double(m) / 1440 * 2 * .pi }
        func arc(_ r: CGFloat, _ from: Double, _ to: Double) -> Path {
            Path { p in p.addArc(center: c, radius: r, startAngle: .radians(from), endAngle: .radians(to), clockwise: false) }
        }
        // the face
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - R, y: c.y - R, width: 2 * R, height: 2 * R)),
                 with: .radialGradient(Gradient(colors: [FA.light.opacity(0.10), FA.light.opacity(0.02)]),
                                       center: c, startRadius: 0, endRadius: R))
        ctx.stroke(Path(ellipseIn: CGRect(x: c.x - R, y: c.y - R, width: 2 * R, height: 2 * R)), with: .color(FA.line), lineWidth: 1)
        // ticks: every quarter hour, longer each hour, longest at 0 · 6 · 12 · 18
        for q in 0..<96 {
            let a = angle(q * 15)
            let len: CGFloat = q % 24 == 0 ? 9 : (q % 4 == 0 ? 5 : 2.5)
            let p1 = CGPoint(x: c.x + (R - 1.5) * cos(a), y: c.y + (R - 1.5) * sin(a))
            let p2 = CGPoint(x: c.x + (R - 1.5 - len) * cos(a), y: c.y + (R - 1.5 - len) * sin(a))
            ctx.stroke(Path { $0.move(to: p1); $0.addLine(to: p2) },
                       with: .color(q % 4 == 0 ? FA.light.opacity(0.75) : FA.light.opacity(0.32)), lineWidth: q % 24 == 0 ? 1.4 : 0.8)
        }
        for (h, label) in [(0, "0"), (6, "6"), (12, "12"), (18, "18")] {
            let a = angle(h * 60), r = R - 0.105 * s
            ctx.draw(Text(label).font(.system(size: 8.5, weight: .medium, design: .monospaced)).foregroundColor(FA.ink2),
                     at: CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a)))
        }
        // the track: the night's sleep, the time gone, the time left
        ctx.stroke(Path(ellipseIn: CGRect(x: c.x - track, y: c.y - track, width: 2 * track, height: 2 * track)),
                   with: .color(FA.track), lineWidth: 3)
        if let sleep {
            let to = sleep.to < sleep.from ? sleep.to + 1440 : sleep.to
            ctx.stroke(arc(track, angle(sleep.from), angle(to)), with: .color(FA.second.opacity(0.55)),
                       style: StrokeStyle(lineWidth: 5, lineCap: .round))
        }
        let gone = now ?? 1440
        var lit = ctx
        lit.addFilter(.shadow(color: FA.glow(0.7), radius: 3))
        lit.stroke(arc(track, angle(0), angle(gone)), with: .color(FA.light.opacity(0.85)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        // the day's moments
        for e in events {
            let a = angle(e.minute)
            let p = CGPoint(x: c.x + track * cos(a), y: c.y + track * sin(a))
            let rect = CGRect(x: p.x - 3.6, y: p.y - 3.6, width: 7.2, height: 7.2)
            if e.done {
                lit.fill(Path(ellipseIn: rect), with: .color(FA.lightHi))
            } else {
                ctx.fill(Path(ellipseIn: rect), with: .color(FA.ground))
                ctx.stroke(Path(ellipseIn: rect), with: .color(FA.light), lineWidth: 1.3)
            }
        }
        // the three score rings
        for (i, ring) in rings.prefix(3).enumerated() {
            let r = Self.ringRadius(i) * s
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(FA.track), lineWidth: 4)
            if let band = ring.band {
                ctx.stroke(arc(r, -.pi / 2 + band.lowerBound * 2 * .pi, -.pi / 2 + band.upperBound * 2 * .pi),
                           with: .color(FA.light.opacity(0.22)), lineWidth: 8)
            }
            if let f = ring.fraction, f > 0 {
                let color = ring.tone == .normal || ring.tone == .nodata ? FA.light : ring.tone.color
                let opacity = 1.0 - 0.18 * Double(i)
                lit.stroke(arc(r, -.pi / 2, -.pi / 2 + min(f, 1) * 2 * .pi), with: .color(color.opacity(opacity)),
                           style: StrokeStyle(lineWidth: 4, lineCap: .round))
            }
        }
    }
}

// MARK: - Étel: the plate in its macro orbits

/// One macro's orbit: how much of the day's goal is eaten, and its signal colour.
public struct FAOrbit: Sendable {
    public var fraction: Double?
    public var color: Color
    public init(_ fraction: Double?, color: Color) { self.fraction = fraction; self.color = color }
}

/// **Étel** as an instrument: the plate floating in three tilted orbits, one per macro, each lit as far as the day's
/// goal is reached, a small light travelling each orbit. The back halves pass behind the plate.
public struct FAOrbitPlate: View {
    let image: Image?
    let orbits: [FAOrbit]
    var paused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.faStill) private var still

    public init(image: Image?, orbits: [FAOrbit], paused: Bool = false) {
        self.image = image; self.orbits = orbits; self.paused = paused
    }

    static func geometry(_ i: Int) -> (rx: CGFloat, ry: CGFloat, tilt: Double, cy: CGFloat) {
        let rx: CGFloat = 0.47 - 0.065 * CGFloat(i)
        return (rx, rx * 0.30, [-9.0, 7.0, -3.0][min(i, 2)], 0.56)
    }

    /// The right-hand end of orbit `i`, where a callout's leader line lands.
    public static func anchor(orbit i: Int) -> UnitPoint {
        let g = geometry(i), t = g.tilt * .pi / 180
        return UnitPoint(x: 0.5 + g.rx * cos(t), y: g.cy + g.rx * sin(t))
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: paused || reduceMotion || still)) { tl in
            let time = reduceMotion ? 0 : tl.date.timeIntervalSinceReferenceDate
            ZStack {
                Canvas { ctx, size in draw(&ctx, size, front: false, time: time) }
                if let image {
                    FAHolo(image).padding(.horizontal, 4)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .scaleEffect(0.5).offset(y: -6)
                }
                Canvas { ctx, size in draw(&ctx, size, front: true, time: time) }
            }
        }
        .accessibilityHidden(true)
    }

    private func draw(_ ctx: inout GraphicsContext, _ size: CGSize, front: Bool, time: Double) {
        let s = min(size.width, size.height)
        let ox = (size.width - s) / 2, oy = (size.height - s) / 2
        var glow = ctx
        glow.addFilter(.shadow(color: FA.glow(0.6), radius: 3))
        for (i, orbit) in orbits.prefix(3).enumerated() {
            let g = Self.geometry(i), tilt = g.tilt * .pi / 180
            func pt(_ t: Double) -> CGPoint {
                let x = g.rx * cos(t) * s, y = g.ry * sin(t) * s
                return CGPoint(x: ox + s / 2 + x * cos(tilt) - y * sin(tilt), y: oy + g.cy * s + x * sin(tilt) + y * cos(tilt))
            }
            func segment(_ from: Double, _ to: Double) -> Path {
                Path { p in
                    let n = max(2, Int(abs(to - from) / (2 * .pi) * 120))
                    for k in 0...n {
                        let t = from + (to - from) * Double(k) / Double(n)
                        let isFront = sin(t) >= 0
                        if isFront == front {
                            if p.isEmpty || k == 0 { p.move(to: pt(t)) } else { p.addLine(to: pt(t)) }
                        } else if !p.isEmpty {
                            p.move(to: pt(t))
                        }
                    }
                }
            }
            let dim = front ? 1.0 : 0.5
            ctx.stroke(segment(0, 2 * .pi), with: .color(orbit.color.opacity(0.26 * dim)), lineWidth: 1)
            let start = Double.pi / 2
            if let f = orbit.fraction, f > 0 {
                let end = start + min(f, 1) * 2 * .pi
                glow.stroke(segment(start, end), with: .color(orbit.color.opacity(dim)),
                            style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                if (sin(end) >= 0) == front {
                    let e = pt(end)
                    glow.fill(Path(ellipseIn: CGRect(x: e.x - 3.8, y: e.y - 3.8, width: 7.6, height: 7.6)), with: .color(orbit.color))
                    ctx.fill(Path(ellipseIn: CGRect(x: e.x - 1.5, y: e.y - 1.5, width: 3, height: 3)), with: .color(.white))
                }
            }
            // the travelling light
            let t = time * (0.35 + 0.12 * Double(i)) + Double(i) * 2.1
            if (sin(t) >= 0) == front {
                let p = pt(t)
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 2, y: p.y - 2, width: 4, height: 4)), with: .color(orbit.color.opacity(0.75 * dim)))
            }
        }
    }
}

// MARK: - Napló: the day's arc with the four check-ins

public enum FAStationState: Sendable { case done, open, missed, upcoming }

/// A check-in on the day's arc: where it sits (0 = the arc's left foot, 1 = its right) and its state.
public struct FAStation: Identifiable, Sendable {
    public let id: String
    public var position: Double
    public var state: FAStationState
    public init(_ id: String, position: Double, state: FAStationState) {
        self.id = id; self.position = position; self.state = state
    }
}

/// **Napló** as an instrument: the day as the sun's arc over a horizon, the four check-ins as stations on it — lit
/// when done, pulsing when open, a warm broken ring when missed — the sun at the present moment, the count beneath.
public struct FADayArc: View {
    let stations: [FAStation]
    let now: Double?
    let value: String
    let caption: String?
    var paused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.faStill) private var still

    public init(stations: [FAStation], now: Double?, value: String, caption: String? = nil, paused: Bool = false) {
        self.stations = stations; self.now = now; self.value = value; self.caption = caption; self.paused = paused
    }

    static let base: CGFloat = 0.74
    static let radius: CGFloat = 0.44

    /// A point on the arc, 0…1 left to right, in the arc's square.
    public static func anchor(_ position: Double) -> UnitPoint {
        let a = Double.pi + max(0, min(position, 1)) * .pi
        return UnitPoint(x: 0.5 + radius * cos(a), y: base + radius * sin(a))
    }

    public var body: some View {
        ZStack {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: paused || reduceMotion || still)) { tl in
                let beat = reduceMotion ? 0.5 : (sin(tl.date.timeIntervalSinceReferenceDate * 2.2) + 1) / 2
                Canvas { ctx, size in draw(&ctx, size, beat: beat) }
            }
            GeometryReader { geo in
                let s = min(geo.size.width, geo.size.height)
                VStack(spacing: 0) {
                    Text(value).font(FAFont.num(30, .light, relativeTo: .title)).monospacedDigit().foregroundStyle(FA.ink)
                    if let caption {
                        Text(caption.uppercased()).font(FAFont.micro).tracking(1).foregroundStyle(FA.light).lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                }
                .frame(maxWidth: s * 0.5)
                .position(x: geo.size.width / 2, y: (geo.size.height - s) / 2 + s * (Self.base - 0.14))
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A nap íve: \(value)\(caption.map { ", \($0)" } ?? "")")
    }

    private func draw(_ ctx: inout GraphicsContext, _ size: CGSize, beat: Double) {
        let s = min(size.width, size.height)
        let ox = (size.width - s) / 2, oy = (size.height - s) / 2
        let c = CGPoint(x: ox + s / 2, y: oy + Self.base * s), r = Self.radius * s
        func at(_ pos: Double) -> CGPoint {
            let a = Double.pi + max(0, min(pos, 1)) * .pi
            return CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a))
        }
        var glow = ctx
        glow.addFilter(.shadow(color: FA.glow(0.7), radius: 3.5))
        // horizon and the glow rising from it
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r * 0.22, width: 2 * r, height: r * 0.44)),
                 with: .radialGradient(Gradient(colors: [FA.light.opacity(0.18), .clear]), center: c, startRadius: 0, endRadius: r))
        ctx.stroke(Path { $0.move(to: CGPoint(x: ox + 4, y: c.y)); $0.addLine(to: CGPoint(x: ox + s - 4, y: c.y)) },
                   with: .color(FA.line), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
        // the arc, its hour ticks, and the part of the day gone
        ctx.stroke(Path { $0.addArc(center: c, radius: r, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false) },
                   with: .color(FA.track), lineWidth: 3)
        for k in 0...18 {
            let a = Double.pi + Double(k) / 18 * .pi
            let p1 = CGPoint(x: c.x + (r + 5) * cos(a), y: c.y + (r + 5) * sin(a))
            let p2 = CGPoint(x: c.x + (r + (k % 3 == 0 ? 10 : 7)) * cos(a), y: c.y + (r + (k % 3 == 0 ? 10 : 7)) * sin(a))
            ctx.stroke(Path { $0.move(to: p1); $0.addLine(to: p2) }, with: .color(FA.light.opacity(k % 3 == 0 ? 0.6 : 0.3)), lineWidth: 0.8)
        }
        let gone = now ?? 1
        if gone > 0 {
            glow.stroke(Path { $0.addArc(center: c, radius: r, startAngle: .degrees(180), endAngle: .degrees(180 + 180 * min(gone, 1)), clockwise: false) },
                        with: .color(FA.light.opacity(0.85)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
        // the stations
        for st in stations {
            let p = at(st.position)
            switch st.state {
            case .done:
                glow.fill(Path(ellipseIn: CGRect(x: p.x - 8, y: p.y - 8, width: 16, height: 16)), with: .color(FA.light))
                ctx.stroke(Path { q in
                    q.move(to: CGPoint(x: p.x - 3.6, y: p.y + 0.2)); q.addLine(to: CGPoint(x: p.x - 0.9, y: p.y + 2.9))
                    q.addLine(to: CGPoint(x: p.x + 4, y: p.y - 2.6))
                }, with: .color(FA.onLight), style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
            case .open:
                let halo = 11 + 6 * beat
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - halo, y: p.y - halo, width: halo * 2, height: halo * 2)),
                         with: .color(FA.light.opacity(0.14 + 0.16 * (1 - beat))))
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 8, y: p.y - 8, width: 16, height: 16)), with: .color(FA.ground))
                glow.stroke(Path(ellipseIn: CGRect(x: p.x - 8, y: p.y - 8, width: 16, height: 16)), with: .color(FA.lightHi), lineWidth: 2)
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 3, y: p.y - 3, width: 6, height: 6)), with: .color(FA.lightHi))
            case .missed:
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 7, y: p.y - 7, width: 14, height: 14)), with: .color(FA.ground))
                ctx.stroke(Path(ellipseIn: CGRect(x: p.x - 7, y: p.y - 7, width: 14, height: 14)), with: .color(FA.warm),
                           style: StrokeStyle(lineWidth: 1.6, dash: [3, 2.4]))
            case .upcoming:
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 6, y: p.y - 6, width: 12, height: 12)), with: .color(FA.ground))
                ctx.stroke(Path(ellipseIn: CGRect(x: p.x - 6, y: p.y - 6, width: 12, height: 12)), with: .color(FA.ink3), lineWidth: 1.2)
            }
        }
        // the sun at the present moment
        if let now, now > 0, now < 1 {
            let p = at(now)
            let halo = 9 + 4 * beat
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - halo, y: p.y - halo, width: halo * 2, height: halo * 2)),
                     with: .radialGradient(Gradient(colors: [FA.lightHi.opacity(0.55), .clear]), center: p, startRadius: 0, endRadius: halo))
            for k in 0..<8 {
                let a = Double(k) * .pi / 4
                ctx.stroke(Path { q in
                    q.move(to: CGPoint(x: p.x + 6 * cos(a), y: p.y + 6 * sin(a)))
                    q.addLine(to: CGPoint(x: p.x + 9.5 * cos(a), y: p.y + 9.5 * sin(a)))
                }, with: .color(FA.lightHi.opacity(0.8)), lineWidth: 1)
            }
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 3.5, y: p.y - 3.5, width: 7, height: 7)), with: .color(FA.lightHi))
        }
    }
}

// MARK: - Edzés: the week's load on the body

/// **Edzés** as an instrument: the drawn body, front and back, as a hologram — every muscle a cell of light, lit by
/// how hard it worked — with a scan line passing over it. Drawn from the app's own muscle shapes (never a picture),
/// so it says exactly what the muscle rows say.
public struct FAMuscleHolo: View {
    let heat: [NKBodyHeat]
    let sides: [NKBodyView]
    var paused: Bool

    public init(_ heat: [NKBodyHeat], sides: [NKBodyView] = [.front, .back], paused: Bool = false) {
        self.heat = heat; self.sides = sides.isEmpty ? [.front] : sides; self.paused = paused
    }

    static let gap: CGFloat = 0.05

    /// Each side's box in the unit square: equal heights, side by side, centred.
    static func layout(_ sides: [NKBodyView]) -> [(NKBodyView, CGRect)] {
        let aspects = sides.map { v -> CGFloat in let b = NKBodyPaths.viewBox(v); return b.width / max(b.height, 1) }
        let h = min(0.98, (1 - gap * CGFloat(max(sides.count - 1, 0))) / max(aspects.reduce(0, +), 0.01))
        let total = h * aspects.reduce(0, +) + gap * CGFloat(max(sides.count - 1, 0))
        var x = (1 - total) / 2
        return zip(sides, aspects).map { v, a in
            defer { x += a * h + gap }
            return (v, CGRect(x: x, y: (1 - h) / 2, width: a * h, height: h))
        }
    }

    /// Where a muscle sits, for a callout's leader line; nil when the muscle is not on the sides shown.
    public static func anchor(_ muscle: String, sides: [NKBodyView] = [.front, .back]) -> UnitPoint? {
        for (view, box) in layout(sides) {
            let slugs = NKBodyMapShapes.shapes(for: muscle).filter { $0.0 == view }.map(\.1)
            guard !slugs.isEmpty else { continue }
            let vb = NKBodyPaths.viewBox(view)
            let rect = NKBodyPaths.shapes(view).filter { slugs.contains($0.slug) }.reduce(CGRect.null) { $0.union($1.path.boundingRect) }
            guard !rect.isNull else { continue }
            let k = box.height / vb.height
            return UnitPoint(x: box.minX + (rect.midX - vb.minX) * k, y: box.minY + (rect.midY - vb.minY) * k)
        }
        return nil
    }

    private var levels: [NKBodyView: [String: Double]] {
        var out: [NKBodyView: [String: Double]] = [:]
        for h in heat where h.level > 0 {
            for (v, slug) in NKBodyMapShapes.shapes(for: h.muscle) {
                out[v, default: [:]][slug] = max(out[v]?[slug] ?? 0, h.level)
            }
        }
        return out
    }

    public var body: some View {
        let lv = levels
        Canvas { ctx, size in
            let s = min(size.width, size.height)
            let ox = (size.width - s) / 2, oy = (size.height - s) / 2
            var glow = ctx
            glow.addFilter(.shadow(color: FA.glow(0.8), radius: 4))
            for (view, box) in Self.layout(sides) {
                let vb = NKBodyPaths.viewBox(view)
                let k = box.height * s / vb.height
                let t = CGAffineTransform(translationX: ox + box.minX * s - vb.minX * k, y: oy + box.minY * s - vb.minY * k)
                    .scaledBy(x: k, y: k)
                for (slug, path) in NKBodyPaths.shapes(view) {
                    let p = path.applying(t)
                    if let level = lv[view]?[slug] {
                        glow.fill(p, with: .color(FA.light.opacity(0.28 + 0.62 * level)))
                        ctx.stroke(p, with: .color(FA.lightHi.opacity(0.9)), lineWidth: 0.7)
                    } else {
                        ctx.fill(p, with: .color(FA.light.opacity(0.06)))
                        ctx.stroke(p, with: .color(FA.light.opacity(0.34)), lineWidth: 0.55)
                    }
                }
            }
        }
        .faScan(paused: paused)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(heat.contains { $0.level > 0 }
                            ? "Izomtérkép: \(heat.filter { $0.level > 0 }.count) izomcsoport terhelve"
                            : "Izomtérkép: nincs terhelés")
    }
}

/// Points on a standing figure picture (2 : 3, centred in a square) for callouts on the Test page.
public enum FAFigurePoint: Sendable {
    case head, chest, heart, waist, hips, hand, thigh, knee, calf
    public var unit: UnitPoint {
        let (x, y): (Double, Double) = switch self {
        case .head: (0.5, 0.10)
        case .chest: (0.5, 0.28)
        case .heart: (0.56, 0.28)
        case .waist: (0.5, 0.44)
        case .hips: (0.5, 0.52)
        case .hand: (0.27, 0.53)
        case .thigh: (0.43, 0.63)
        case .knee: (0.44, 0.74)
        case .calf: (0.56, 0.84)
        }
        return UnitPoint(x: 0.5 + (x - 0.5) * 2.0 / 3.0, y: y)
    }
}

// MARK: - Scan line

public extension View {
    /// A line of light passing slowly down over the view's own drawing (stands still at the top with Reduce Motion).
    func faScan(paused: Bool = false) -> some View { modifier(FAScan(paused: paused)) }
}

struct FAScan: ViewModifier {
    var paused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.faStill) private var still
    func body(content: Content) -> some View {
        content.overlay {
            if !reduceMotion {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: paused || still)) { tl in
                    GeometryReader { geo in
                        let phase = tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 4.2) / 4.2
                        let y = geo.size.height * (phase * 1.2 - 0.1)
                        LinearGradient(colors: [.clear, FA.lightHi.opacity(0.75), .clear], startPoint: .top, endPoint: .bottom)
                            .frame(height: 22).position(x: geo.size.width / 2, y: y)
                    }
                }
                .mask { content }
                .blendMode(.plusLighter)
                .allowsHitTesting(false)
            }
        }
    }
}

// MARK: - Modules: the doors under the stage

/// A door to a room: its hologram object, the room's name, one number or note.
public struct FAModule: View {
    let title: String
    let icon: String
    var value: String?
    var note: String?
    var image: Image?
    var lit: Bool
    public init(_ title: String, icon: String, value: String? = nil, note: String? = nil, image: Image? = nil, lit: Bool = false) {
        self.title = title; self.icon = icon; self.value = value; self.note = note; self.image = image; self.lit = lit
    }
    public var body: some View {
        VStack(spacing: 3) {
            ZStack {
                Ellipse().fill(RadialGradient(colors: [FA.glow(0.30), .clear], center: .center, startRadius: 0, endRadius: 30))
                    .frame(width: 66, height: 22).offset(y: 18)
                if let image {
                    FAHolo(image).frame(width: 52, height: 46)
                } else {
                    Image(systemName: icon).font(.system(size: 24, weight: .light)).foregroundStyle(FA.light)
                        .shadow(color: FA.glow(0.6), radius: 4)
                }
            }
            .frame(height: 50)
            .accessibilityHidden(true)
            Text(title).font(.custom(Lagy.outfitFamily, size: 12.5, relativeTo: .footnote).weight(.medium))
                .foregroundStyle(FA.ink).lineLimit(1).minimumScaleFactor(0.7)
            HStack(spacing: 3) {
                if let value {
                    Text(value).font(FAFont.num(12, .medium, relativeTo: .caption)).foregroundStyle(FA.light).monospacedDigit()
                }
                if let note {
                    Text(note).font(.custom(Lagy.manropeFamily, size: 9.5, relativeTo: .caption2).weight(.medium))
                        .foregroundStyle(FA.ink2)
                }
            }
            .lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 6).padding(.top, 8).padding(.bottom, 9)
        .frame(maxWidth: .infinity)
        .background { FAPanelBackground(radius: FA.rCell, style: lit ? .active : .standard) }
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([title, value, note].compactMap { $0 }.joined(separator: ", "))
    }
}

// MARK: - The light track (a day's moments)

public enum FATrackState: Sendable { case done, now, next, missed }

public struct FATrackItem: Identifiable {
    public let id: String
    public var time: String
    public var title: String
    public var detail: String?
    public var state: FATrackState
    public var hint: String?
    public var action: (() -> Void)?
    public init(_ id: String, time: String, title: String, detail: String? = nil, state: FATrackState,
                hint: String? = nil, action: (() -> Void)? = nil) {
        self.id = id; self.time = time; self.title = title; self.detail = detail; self.state = state
        self.hint = hint; self.action = action
    }
}

/// A vertical line of light through the day's moments: lit up to now, the present one pulsing, the rest hollow.
public struct FALightTrack: View {
    let items: [FATrackItem]
    public init(_ items: [FATrackItem]) { self.items = items }
    public var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                row(item, first: i == 0, last: i == items.count - 1,
                    litBelow: i + 1 < items.count && [.done, .now].contains(items[i + 1].state))
            }
        }
    }

    @ViewBuilder private func row(_ item: FATrackItem, first: Bool, last: Bool, litBelow: Bool) -> some View {
        let face = HStack(alignment: .top, spacing: 10) {
            Text(item.time).font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(item.state == .now ? FA.lightHi : FA.ink2)
                .frame(width: 42, alignment: .trailing).padding(.top, 3)
            ZStack(alignment: .top) {
                VStack(spacing: 0) {
                    Rectangle().fill(first ? .clear : (item.state == .next || item.state == .missed ? FA.lineSoft : FA.light.opacity(0.7)))
                        .frame(width: 1.6, height: 9)
                    Rectangle().fill(last ? .clear : (litBelow ? FA.light.opacity(0.7) : FA.lineSoft)).frame(width: 1.6)
                        .frame(maxHeight: .infinity)
                }
                node(item.state).padding(.top, 4)
            }
            .frame(width: 16)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(FAFont.title).foregroundStyle(item.state == .next ? FA.ink2 : FA.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let d = item.detail {
                    Text(d).font(FAFont.caption).foregroundStyle(item.state == .missed ? FA.warm : FA.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.bottom, last ? 0 : 14)
            Spacer(minLength: 0)
            if item.action != nil {
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(FA.light)
                    .padding(.top, 4).accessibilityHidden(true)
            }
        }
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([item.time, item.title, item.detail, spoken(item.state)].compactMap { $0 }.joined(separator: ", "))
        if let action = item.action {
            Button { FAHaptics.tap(); action() } label: { face }.buttonStyle(FAPressStyle())
                .accessibilityHint(item.hint ?? "Megnyitja")
        } else {
            face
        }
    }

    private func spoken(_ s: FATrackState) -> String {
        switch s { case .done: "kész"; case .now: "most"; case .next: "később"; case .missed: "kimaradt" }
    }

    @ViewBuilder private func node(_ s: FATrackState) -> some View {
        switch s {
        case .done: Circle().fill(FA.light).frame(width: 9, height: 9).shadow(color: FA.glow(0.7), radius: 3)
        case .now:
            ZStack {
                Circle().fill(FA.glow(0.3)).frame(width: 16, height: 16)
                Circle().strokeBorder(FA.lightHi, lineWidth: 2).background(Circle().fill(FA.ground)).frame(width: 12, height: 12)
            }
            .offset(y: -2)
        case .next: Circle().strokeBorder(FA.ink3, lineWidth: 1.3).background(Circle().fill(FA.ground)).frame(width: 9, height: 9)
        case .missed: Circle().strokeBorder(FA.warm, style: StrokeStyle(lineWidth: 1.3, dash: [2.4, 2])).background(Circle().fill(FA.ground))
            .frame(width: 10, height: 10)
        }
    }
}

// MARK: - Segments and columns

/// A row of segments: parts done, the current one outlined and glowing, the rest dark (block weeks, sets, checks).
public struct FASegments: View {
    let total: Int
    let done: Int
    var current: Int?
    var labels: [String]?
    var tone: FATone
    public init(total: Int, done: Int, current: Int? = nil, labels: [String]? = nil, tone: FATone = .normal) {
        self.total = max(total, 0); self.done = done; self.current = current; self.labels = labels; self.tone = tone
    }
    public var body: some View {
        HStack(alignment: .top, spacing: 3) {
            ForEach(0..<total, id: \.self) { i in
                VStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(i < done ? tone.color : FA.track)
                        .overlay {
                            if i == current {
                                RoundedRectangle(cornerRadius: 2, style: .continuous).strokeBorder(FA.lightHi, lineWidth: 1.4)
                            }
                        }
                        .shadow(color: i == current || i < done ? FA.glow(0.5) : .clear, radius: 3)
                        .frame(height: 8)
                    if let labels, i < labels.count {
                        Text(labels[i]).font(.system(size: 9, weight: .medium, design: .monospaced))
                            .foregroundStyle(i == current ? FA.lightHi : FA.ink3).lineLimit(1).minimumScaleFactor(0.6)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(done) / \(total)")
    }
}

/// One light column: a value against its scale.
public struct FAColumn: Identifiable, Sendable {
    public let id: String
    public var title: String
    public var value: Double?
    public var max: Double
    public var display: String?
    public var tone: FATone
    public init(_ id: String, title: String, value: Double?, max: Double, display: String? = nil, tone: FATone = .normal) {
        self.id = id; self.title = title; self.value = value; self.max = max; self.display = display; self.tone = tone
    }
}

/// Light columns side by side, filling from the floor like a level (the day's energy, mood, tension…).
public struct FAColumns: View {
    let columns: [FAColumn]
    var height: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    public init(_ columns: [FAColumn], height: CGFloat = 92) { self.columns = columns; self.height = height }
    public var body: some View {
        HStack(alignment: .bottom, spacing: 14) {
            ForEach(columns) { c in
                let f = c.value.map { Swift.max(0, Swift.min($0 / Swift.max(c.max, 0.0001), 1)) } ?? 0
                VStack(spacing: 6) {
                    Text(c.display ?? "–").font(FAFont.num(18, .regular, relativeTo: .title3)).monospacedDigit()
                        .foregroundStyle(c.value == nil ? FA.ink3 : FA.ink).lineLimit(1).minimumScaleFactor(0.6)
                    ZStack(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 6, style: .continuous).fill(FA.track)
                        ForEach(1..<4) { k in
                            Rectangle().fill(FA.lineSoft).frame(height: 1).offset(y: -height * CGFloat(k) / 4)
                        }
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(LinearGradient(colors: [c.tone == .normal ? FA.lightHi : c.tone.color,
                                                          (c.tone == .normal ? FA.light : c.tone.color).opacity(0.35)],
                                                 startPoint: .top, endPoint: .bottom))
                            .frame(height: height * (shown ? f : 0))
                            .shadow(color: FA.glow(0.55), radius: 5)
                    }
                    .frame(width: 22, height: height)
                    Text(c.title).font(FAFont.micro).tracking(0.6).foregroundStyle(FA.ink2).lineLimit(1).minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(c.title): \(c.display ?? "nincs adat")")
            }
        }
        .onAppear {
            if reduceMotion { shown = true } else { withAnimation(FAMotion.gauge.delay(0.1)) { shown = true } }
        }
    }
}

// MARK: - Transmission head

/// The head of a message from Atlas: a pulsing signal dot, the source, the time — an incoming transmission.
public struct FASignalHead: View {
    let source: String
    var time: String?
    var trailing: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false
    public init(_ source: String = "ATLAS", time: String? = nil, trailing: String? = nil) {
        self.source = source; self.time = time; self.trailing = trailing
    }
    public var body: some View {
        HStack(spacing: 7) {
            ZStack {
                Circle().fill(FA.glow(0.4)).frame(width: 14, height: 14).scaleEffect(pulse ? 1.3 : 0.7).opacity(pulse ? 0 : 1)
                Circle().fill(FA.lightHi).frame(width: 6, height: 6)
            }
            .frame(width: 14, height: 14)
            Text(source.uppercased()).font(.system(size: 10.5, weight: .semibold, design: .monospaced)).tracking(1.6)
                .foregroundStyle(FA.light)
            if let time {
                Text("· \(time)").font(.system(size: 10.5, weight: .medium, design: .monospaced)).foregroundStyle(FA.ink2)
            }
            Spacer(minLength: 0)
            if let trailing {
                Text(trailing.uppercased()).font(FAFont.micro).tracking(0.8).foregroundStyle(FA.ink2)
            }
        }
        .accessibilityElement(children: .combine)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeOut(duration: 1.6).repeatForever(autoreverses: false)) { pulse = true }
        }
    }
}
