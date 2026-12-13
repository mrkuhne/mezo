import SwiftUI

// ATLAS · Fényasztal: the stage — the Atlas ring on its plinth projecting a page's hologram, the rail of section
// shortcuts on its left and the three score cells on its right. The ring and plinth are drawn once; only the thin
// sweep on the ring and the hologram move, at 30 fps, and only while the stage is on screen.

/// The ring on the plinth with a hologram standing in it.
public struct FAStage<Hologram: View>: View {
    var paused: Bool
    @ViewBuilder var hologram: Hologram
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.faStill) private var still
    public init(paused: Bool = false, @ViewBuilder hologram: () -> Hologram) {
        self.paused = paused; self.hologram = hologram()
    }

    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let d = min(w * 0.9, h * 0.68)
            let ringY = h * 0.40
            ZStack {
                FAPlinth().frame(width: min(w, d * 1.25), height: d * 0.46).position(x: w / 2, y: h - d * 0.23)
                // the light the plinth throws up into the ring
                Ellipse().fill(RadialGradient(colors: [FA.glow(scheme == .dark ? 0.35 : 0.5), .clear],
                                              center: .center, startRadius: 0, endRadius: d * 0.5))
                    .frame(width: d * 0.9, height: d * 0.5).position(x: w / 2, y: ringY + d * 0.32)
                FARingPortal(diameter: d, paused: paused || reduceMotion || still).position(x: w / 2, y: ringY)
                hologram.frame(width: d * 0.6, height: d * 0.6).position(x: w / 2, y: ringY)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Three stacked discs, the top one lit.
struct FAPlinth: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let dark = scheme == .dark
            let steel = dark ? [Color(hex: 0x15232E), Color(hex: 0x060C12)] : [Color.white, Color(hex: 0xCBDAE2)]
            ZStack {
                disc(w, h * 0.62, steel).position(x: w / 2, y: h * 0.66)
                Ellipse().trim(from: 0.05, to: 0.45).stroke(FA.line, lineWidth: 1)
                    .frame(width: w * 0.98, height: h * 0.6).position(x: w / 2, y: h * 0.66)
                // the short lit dashes on the base, left and right
                Ellipse().trim(from: 0.36, to: 0.42).stroke(FA.light, style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                    .frame(width: w * 0.9, height: h * 0.52).position(x: w / 2, y: h * 0.69)
                    .shadow(color: FA.glow(0.7), radius: 4)
                Ellipse().trim(from: 0.08, to: 0.14).stroke(FA.light, style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                    .frame(width: w * 0.9, height: h * 0.52).position(x: w / 2, y: h * 0.69)
                    .shadow(color: FA.glow(0.7), radius: 4)
                disc(w * 0.78, h * 0.5, steel).position(x: w / 2, y: h * 0.5)
                Ellipse().trim(from: 0.0, to: 0.5).stroke(FA.lineStrong.opacity(0.75), lineWidth: 1.4)
                    .frame(width: w * 0.78, height: h * 0.5).position(x: w / 2, y: h * 0.5)
                    .shadow(color: FA.glow(0.6), radius: 5)
                disc(w * 0.52, h * 0.34, steel).position(x: w / 2, y: h * 0.38)
                Ellipse().fill(RadialGradient(colors: [FA.lightHi.opacity(dark ? 0.75 : 0.5), FA.light.opacity(0.15), .clear],
                                              center: .center, startRadius: 0, endRadius: w * 0.24))
                    .frame(width: w * 0.48, height: h * 0.3).position(x: w / 2, y: h * 0.38)
                Ellipse().stroke(FA.lightHi, lineWidth: 1.2).frame(width: w * 0.52, height: h * 0.34)
                    .position(x: w / 2, y: h * 0.38).shadow(color: FA.glow(0.8), radius: 6)
            }
        }
        .drawingGroup()
    }

    private func disc(_ w: CGFloat, _ h: CGFloat, _ steel: [Color]) -> some View {
        Ellipse().fill(LinearGradient(colors: steel, startPoint: .top, endPoint: .bottom))
            .overlay { Ellipse().stroke(FA.line, lineWidth: 1) }
            .frame(width: w, height: h)
    }
}

/// The upright ring: a steel band with depth, lit strips on its edges, and one bright sweep going round.
struct FARingPortal: View {
    let diameter: CGFloat
    var paused: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let band = diameter * 0.105
        let dark = scheme == .dark
        let steel = dark ? [Color(hex: 0x2A3D4A), Color(hex: 0x0A1218), Color(hex: 0x1D2D38)]
                         : [Color.white, Color(hex: 0xBFD0D9), Color(hex: 0xF2F7F9)]
        ZStack {
            Group {
                // the far rim: the ring's depth
                Circle().stroke(dark ? Color(hex: 0x050A0F) : Color(hex: 0xA9BCC6), lineWidth: band)
                    .frame(width: diameter - band, height: diameter - band).offset(x: band * 0.55)
                Circle().stroke(FA.light.opacity(0.55), lineWidth: 1.2)
                    .frame(width: diameter - band * 2, height: diameter - band * 2).offset(x: band * 0.55)
                // the near band
                Circle().stroke(LinearGradient(colors: steel, startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: band)
                    .frame(width: diameter - band, height: diameter - band)
                Circle().stroke(FA.line, lineWidth: 1).frame(width: diameter, height: diameter)
                // lit strips: the inner edge and a groove in the middle of the band
                Circle().stroke(FA.lightHi, lineWidth: 1.6)
                    .frame(width: diameter - band * 2, height: diameter - band * 2)
                    .shadow(color: FA.glow(0.9), radius: 6)
                Circle().trim(from: 0.56, to: 0.94).stroke(FA.light.opacity(0.8), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                    .frame(width: diameter - band, height: diameter - band)
                Circle().trim(from: 0.08, to: 0.32).stroke(FA.light.opacity(0.5), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                    .frame(width: diameter - band, height: diameter - band)
            }
            .padding(band)          // the far rim reaches past the ring's own frame: give the raster room for it
            .drawingGroup()
            .padding(-band)
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: paused)) { tl in
                let turn = tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 9) / 9
                Circle().trim(from: 0, to: 0.09)
                    .stroke(LinearGradient(colors: [.clear, FA.lightHi], startPoint: .leading, endPoint: .trailing),
                            style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                    .frame(width: diameter - band * 2, height: diameter - band * 2)
                    .rotationEffect(.degrees(turn * 360))
                    .shadow(color: FA.glow(0.9), radius: 5)
            }
        }
        .scaleEffect(x: 0.94, y: 1)
        .frame(width: diameter, height: diameter)
    }
}

/// The Atlas globe: a wire sphere turning slowly, a tilted orbit with one moving point. Drawn, never a picture.
public struct FAGlobe: View {
    var paused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.faStill) private var still
    public init(paused: Bool = false) { self.paused = paused }
    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: paused || reduceMotion || still)) { tl in
            let t = reduceMotion ? 0 : tl.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                let R = min(size.width, size.height) / 2 - 3
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let rot = t * 0.26
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - R, y: c.y - R, width: 2 * R, height: 2 * R)),
                         with: .radialGradient(Gradient(colors: [FA.light.opacity(0.16), FA.light.opacity(0.02)]),
                                               center: CGPoint(x: c.x - R * 0.3, y: c.y - R * 0.3), startRadius: 0, endRadius: R * 1.3))
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - R, y: c.y - R, width: 2 * R, height: 2 * R)),
                           with: .color(FA.lightHi), lineWidth: 1.3)
                for lat in [-60.0, -30, 0, 30, 60] {
                    let a = lat * .pi / 180
                    let rx = R * cos(a), y = c.y - R * sin(a) * 0.98
                    ctx.stroke(Path(ellipseIn: CGRect(x: c.x - rx, y: y - rx * 0.16, width: 2 * rx, height: rx * 0.32)),
                               with: .color(FA.light.opacity(lat == 0 ? 0.8 : 0.42)), lineWidth: lat == 0 ? 1.1 : 0.8)
                }
                for k in 0..<6 {
                    let phase = rot + Double(k) * .pi / 6
                    let rx = R * abs(cos(phase))
                    ctx.stroke(Path(ellipseIn: CGRect(x: c.x - rx, y: c.y - R, width: 2 * rx, height: 2 * R)),
                               with: .color(FA.light.opacity(0.25 + 0.4 * abs(sin(phase)))), lineWidth: 0.8)
                }
                // lit points on the surface: the places the day has touched
                for (lon, lat) in [(0.4, 0.5), (1.9, -0.2), (3.1, 0.7), (4.4, -0.55), (5.3, 0.15)] {
                    let z = cos(lat) * cos(lon + rot)
                    guard z > 0 else { continue }
                    let p = CGPoint(x: c.x + R * cos(lat) * sin(lon + rot), y: c.y - R * sin(lat))
                    let s = 1.6 + 2.2 * z
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - s * 2, y: p.y - s * 2, width: s * 4, height: s * 4)), with: .color(FA.light.opacity(0.22)))
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - s / 2, y: p.y - s / 2, width: s, height: s)), with: .color(FA.lightHi))
                }
                // the orbit and its moving point
                var orbit = ctx
                orbit.translateBy(x: c.x, y: c.y)
                orbit.rotate(by: .degrees(-18))
                let ox = R * 1.22, oy = R * 0.3
                orbit.stroke(Path(ellipseIn: CGRect(x: -ox, y: -oy, width: 2 * ox, height: 2 * oy)),
                             with: .color(FA.light.opacity(0.5)), style: StrokeStyle(lineWidth: 0.9, dash: [3, 4]))
                let oa = t * 0.5
                let sp = CGPoint(x: ox * cos(oa), y: oy * sin(oa))
                orbit.fill(Path(ellipseIn: CGRect(x: sp.x - 6, y: sp.y - 6, width: 12, height: 12)), with: .color(FA.light.opacity(0.25)))
                orbit.fill(Path(ellipseIn: CGRect(x: sp.x - 2.4, y: sp.y - 2.4, width: 4.8, height: 4.8)), with: .color(FA.lightHi))
            }
        }
        .accessibilityHidden(true)
    }
}

/// A hologram from a picture generated on black: the picture's brightness becomes light (dark) or ink (light).
public struct FAHolo: View {
    let image: Image
    var glow: Bool
    @Environment(\.colorScheme) private var scheme
    public init(_ image: Image, glow: Bool = true) { self.image = image; self.glow = glow }
    public var body: some View {
        LinearGradient(colors: scheme == .dark ? [FA.lightHi, FA.light, FA.lightDeep] : [FA.lightDeep, FA.light],
                       startPoint: .top, endPoint: .bottom)
            .mask { image.resizable().scaledToFit().luminanceToAlpha() }
            .shadow(color: glow ? FA.glow(0.5) : .clear, radius: 6)
            .accessibilityHidden(true)
    }
}

/// One shortcut on the rail.
public struct FARailItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let icon: String
    public init(_ id: String, _ title: String, icon: String) { self.id = id; self.title = title; self.icon = icon }
}

/// The left rail: the page's sections as icon + label cells; a tap jumps there.
public struct FARail: View {
    let items: [FARailItem]
    var active: String?
    let onPick: (String) -> Void
    public init(_ items: [FARailItem], active: String? = nil, onPick: @escaping (String) -> Void) {
        self.items = items; self.active = active; self.onPick = onPick
    }
    public var body: some View {
        VStack(spacing: 2) {
            ForEach(items) { item in
                let on = item.id == active
                Button { FAHaptics.select(); onPick(item.id) } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.icon).font(.system(size: 17, weight: .light))
                        Text(item.title).font(.custom(Lagy.outfitFamily, size: 9.5, relativeTo: .caption2).weight(.medium))
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .foregroundStyle(on ? FA.lightHi : FA.ink2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background {
                        if on {
                            RoundedRectangle(cornerRadius: 10, style: .continuous).fill(FA.cellLit)
                                .overlay { RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(FA.lineStrong, lineWidth: 1.2) }
                                .shadow(color: FA.glow(0.5), radius: 6)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(FAPressStyle())
                .frame(minHeight: 44)
                .accessibilityLabel(item.title)
                .accessibilityHint("Odaugrik az oldalon")
            }
        }
        .padding(4)
        .frame(width: 62)
        .background { FAPanelBackground(radius: FA.rPanel) }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

/// One of the three readouts on the right of the stage: a small dial with its number, its name and a caption.
public struct FAScoreCell: View {
    let title: String
    var value: String?
    var caption: String?
    var fraction: Double?
    var band: ClosedRange<Double>?
    var tone: FATone
    var waiting: Bool
    public init(_ title: String, value: String?, caption: String? = nil, fraction: Double? = nil,
                band: ClosedRange<Double>? = nil, tone: FATone = .normal, waiting: Bool = false) {
        self.title = title; self.value = value; self.caption = caption; self.fraction = fraction
        self.band = band; self.tone = tone; self.waiting = waiting
    }
    public var body: some View {
        VStack(spacing: 3) {
            FAGauge(value: fraction, band: band, tone: value == nil ? .nodata : tone, lineWidth: 4, ticks: false) {
                Text(value ?? "–").font(FAFont.num(19, .regular, relativeTo: .title3)).monospacedDigit()
                    .foregroundStyle(value == nil ? FA.ink3 : FA.ink).lineLimit(1).minimumScaleFactor(0.5)
                    .contentTransition(.numericText()).padding(.horizontal, 8)
            }
            .frame(width: 50, height: 50)
            Text(title).font(.custom(Lagy.outfitFamily, size: 11, relativeTo: .caption2).weight(.medium))
                .foregroundStyle(FA.ink).lineLimit(1).minimumScaleFactor(0.7)
            if waiting {
                RoundedRectangle(cornerRadius: 2).fill(FA.track).frame(width: 46, height: 7).faShimmer()
            } else if let caption {
                Text(caption).font(.custom(Lagy.manropeFamily, size: 9.5, relativeTo: .caption2).weight(.medium))
                    .foregroundStyle(tone == .normal || tone == .nodata ? FA.ink2 : tone.color)
                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
            }
        }
        .padding(.horizontal, 4).padding(.vertical, 7)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { FAPanelBackground(radius: FA.rCell) }
        .contentShape(.rect)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(waiting ? "\(title), töltöm" : [title, value, caption].compactMap { $0 }.joined(separator: ", "))
    }
}

/// The whole top of a page: rail · stage · three score cells.
public struct FAStageRow<Hologram: View, Cells: View>: View {
    let rail: [FARailItem]
    var activeRail: String?
    var paused: Bool
    var height: CGFloat
    let onRail: (String) -> Void
    @ViewBuilder var hologram: Hologram
    @ViewBuilder var cells: Cells
    public init(rail: [FARailItem], activeRail: String? = nil, paused: Bool = false, height: CGFloat = 276,
                onRail: @escaping (String) -> Void, @ViewBuilder hologram: () -> Hologram, @ViewBuilder cells: () -> Cells) {
        self.rail = rail; self.activeRail = activeRail; self.paused = paused; self.height = height
        self.onRail = onRail; self.hologram = hologram(); self.cells = cells()
    }
    public var body: some View {
        HStack(alignment: .center, spacing: 8) {
            if !rail.isEmpty { FARail(rail, active: activeRail, onPick: onRail) }
            FAStage(paused: paused) { hologram }.frame(maxWidth: .infinity)
            VStack(spacing: 6) { cells }.frame(width: 92)
        }
        .frame(height: height)
    }
}
