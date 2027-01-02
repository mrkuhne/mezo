import SwiftUI

// ATLAS · Porcelán — data on the porcelain: the dial, bars, a spark line, a stat, the free carousel.
// Marks are native vector, glazed: a pressed-in groove, the woven bands of the mark.

/// The Porcelán dial: a groove pressed into the tile and the woven band of the Atlas mark filling it. `value == nil` is "no data"
/// (a dash, never a zero). The arc draws itself in on appear and follows every change.
public struct PCDial: View {
    @Environment(\.pcSkin) private var skin
    @Environment(\.pcGroove) private var groove
    let value: Double?
    var max: Double
    var hue: PCHue
    /// A target band on the same scale: a thin arc outside the groove.
    var band: ClosedRange<Double>?
    var size: CGFloat
    var valueText: String?
    var unit: String?
    /// The value ran past `max`: the last band turns to the over-the-limit red.
    var over: Bool
    /// The things it counts („3/5"): one band for each. `nil` = a share or a score, cut like the mark.
    var parts: Int?
    var accessibilityName: String

    @State private var drawn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(value: Double?, max: Double = 100, hue: PCHue, band: ClosedRange<Double>? = nil, size: CGFloat = 120,
                valueText: String? = nil, unit: String? = nil, over: Bool = false, parts: Int? = nil, accessibilityName: String = "Pontszám") {
        self.value = value; self.max = max; self.hue = hue; self.band = band; self.size = size
        self.valueText = valueText; self.unit = unit; self.over = over; self.parts = parts; self.accessibilityName = accessibilityName
    }

    /// The ring itself: a target band stands outside it, in the frame's edge.
    private var ring: CGFloat { band == nil ? size : size - 2 * Self.bandRoom }
    /// What a target band takes on each side; a dial without one beside it adds this much padding to match.
    public static let bandRoom: CGFloat = 7
    private var line: CGFloat { Swift.max(8, ring * 0.145) }
    private var bands: [PCWovenBand] {
        // the area's own hue; the five colours together belong to Atlas itself (owner, 2026-12-28)
        let n = PCWoven.count(parts: parts)
        var b = PCWoven.bands(n, colors: hue == .action ? PCWoven.areas : PCWoven.tones(hue, n))
        if over, let last = b.popLast() { b.append(PCWovenBand(from: last.from, to: last.to, color: PC.worse)) }
        return b
    }
    private var fraction: Double {
        guard let value, max > 0 else { return 0 }
        return Swift.min(Swift.max(value / max, 0), 1)
    }

    public var body: some View {
        let shown = drawn || reduceMotion ? fraction : 0
        ZStack {
            // the groove
            Circle().stroke(groove ?? skin.well, lineWidth: line)
            Circle().stroke(PC.shade(0.10), lineWidth: 1).padding(-line / 2 + 0.5)
            Circle().stroke(PC.rim.opacity(0.8), lineWidth: 1).padding(line / 2 - 0.5)
            // the woven bands, as far as the value
            if value != nil { PCWovenRing(bands: bands, shown: shown, line: line).padding(-line / 2) }
            // the target band, outside the groove, over the ring's light
            if let band, max > 0 {
                Circle().trim(from: Swift.max(0, band.lowerBound / max), to: Swift.min(1, band.upperBound / max))
                    .stroke(hue.text.opacity(0.55), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(-line / 2 - 5)
            }
            // the reading
            VStack(spacing: -2) {
                Text(value == nil ? "–" : (valueText ?? "\(Int((value ?? 0).rounded()))"))
                    .font(PCFont.number(ring * 0.28, .semibold, relativeTo: .title))
                    .foregroundStyle(value == nil ? PC.ink3 : PC.ink)
                    .contentTransition(.numericText())
                    .lineLimit(1).minimumScaleFactor(0.4).frame(maxWidth: ring * 0.66)
                if let unit, value != nil {
                    Text(unit).font(.system(size: Swift.max(10, ring * 0.10), weight: .semibold, design: .rounded))
                        .foregroundStyle(PC.ink3)
                }
            }
            // small dials (a tile's corner) keep room for two digits
            .padding(Swift.min(line + 4, ring * 0.16))
        }
        .padding(line / 2 + (band == nil ? 0 : Self.bandRoom))
        .frame(width: size, height: size)
        .animation(reduceMotion ? nil : .spring(response: 0.6, dampingFraction: 0.9), value: shown)
        .animation(reduceMotion ? nil : PCMotion.component, value: valueText)
        .onAppear { drawn = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityName)
        .accessibilityValue(value == nil ? "nincs adat" : (valueText ?? "\(Int((value ?? 0).rounded()))") + (unit.map { " \($0)" } ?? ""))
    }
}

/// A horizontal measure in a pressed groove.
public struct PCBar: View {
    @Environment(\.pcSkin) private var skin
    @Environment(\.pcGroove) private var groove
    let fraction: Double
    var hue: PCHue
    var height: CGFloat
    @State private var drawn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public init(fraction: Double, hue: PCHue, height: CGFloat = 8) {
        self.fraction = fraction; self.hue = hue; self.height = height
    }
    public var body: some View {
        let f = min(max(fraction, 0), 1)
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill((groove ?? skin.well).shadow(.inner(color: PC.shade(0.14), radius: 2, y: 1)))
                Capsule().fill(LinearGradient(colors: [hue.strong.opacity(0.75), hue.strong], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(f > 0 ? height : 0, geo.size.width * (drawn || reduceMotion ? f : 0)))
            }
        }
        .frame(height: height)
        .animation(reduceMotion ? nil : .spring(response: 0.7, dampingFraction: 0.88), value: f)
        .animation(reduceMotion ? nil : .spring(response: 0.7, dampingFraction: 0.88), value: drawn)
        .onAppear { drawn = true }
        .accessibilityHidden(true)
    }
}

/// A quiet trend line with a soft fill under it; the last point carries a bead. Gaps (nil) are skipped.
public struct PCSpark: View {
    let values: [Double?]
    var hue: PCHue
    var target: Double?
    public init(values: [Double?], hue: PCHue, target: Double? = nil) { self.values = values; self.hue = hue; self.target = target }

    public var body: some View {
        GeometryReader { geo in
            let pts = points(in: geo.size)
            ZStack {
                if let target, let y = yFor(target, in: geo.size) {
                    Path { p in p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: geo.size.width, y: y)) }
                        .stroke(PC.ink3.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                }
                if pts.count > 1 {
                    Path { p in
                        p.move(to: CGPoint(x: pts[0].x, y: geo.size.height))
                        pts.forEach { p.addLine(to: $0) }
                        p.addLine(to: CGPoint(x: pts[pts.count - 1].x, y: geo.size.height))
                        p.closeSubpath()
                    }
                    .fill(LinearGradient(colors: [hue.strong.opacity(0.26), hue.strong.opacity(0)], startPoint: .top, endPoint: .bottom))
                    Path { p in p.move(to: pts[0]); pts.dropFirst().forEach { p.addLine(to: $0) } }
                        .stroke(hue.strong, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                }
                if let last = pts.last {
                    Circle().fill(PC.tile).frame(width: 10, height: 10)
                        .overlay(Circle().strokeBorder(hue.strong, lineWidth: 2.5))
                        .position(last)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private var range: (lo: Double, hi: Double)? {
        var all = values.compactMap { $0 }
        if let target { all.append(target) }
        guard let lo = all.min(), let hi = all.max() else { return nil }
        let pad = max((hi - lo) * 0.15, 0.0001)
        return (lo - pad, hi + pad)
    }
    private func yFor(_ v: Double, in size: CGSize) -> CGFloat? {
        guard let r = range else { return nil }
        return size.height * (1 - CGFloat((v - r.lo) / (r.hi - r.lo)))
    }
    private func points(in size: CGSize) -> [CGPoint] {
        guard values.count > 1 else { return [] }
        let step = size.width / CGFloat(values.count - 1)
        return values.enumerated().compactMap { i, v in
            guard let v, let y = yFor(v, in: size) else { return nil }
            return CGPoint(x: CGFloat(i) * step, y: y)
        }
    }
}

/// A reading: the quiet label over a number with its unit.
public struct PCStat: View {
    let label: String
    let value: String
    var unit: String?
    var hue: PCHue?
    var size: CGFloat
    public init(_ label: String, value: String, unit: String? = nil, hue: PCHue? = nil, size: CGFloat = 24) {
        self.label = label; self.value = value; self.unit = unit; self.hue = hue; self.size = size
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).pcLabel()
                .lineLimit(1).minimumScaleFactor(0.8)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(PCFont.number(size, .semibold, relativeTo: .title3)).foregroundStyle(hue?.text ?? PC.ink)
                    .contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.6)
                if let unit {
                    Text(unit).font(.system(.footnote, design: .rounded).weight(.medium)).foregroundStyle(PC.ink3).lineLimit(1)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The dots under a free carousel.
public struct PCDots: View {
    let count: Int
    let index: Int
    public init(count: Int, index: Int) { self.count = count; self.index = index }
    public var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<max(count, 0), id: \.self) { i in
                Capsule().fill(i == index ? PC.action : PC.ink3.opacity(0.3))
                    .frame(width: i == index ? 18 : 6, height: 6)
            }
        }
        .animation(PCMotion.component, value: index)
        .accessibilityHidden(true)
    }
}

/// A free carousel: tiles that swipe on the bare ground, snapping one by one, with the dots under them.
/// (Owner rule: a carousel never sits inside a card.) At accessibility type sizes it becomes a plain stack.
public struct PCCarousel<Item: Identifiable, Page: View>: View {
    let items: [Item]
    var pageWidthFraction: CGFloat
    /// The page somebody asked for from elsewhere on the screen; a change turns the row to it.
    var shown: Item.ID?
    @ViewBuilder var page: (Item) -> Page
    @State private var current: Item.ID?
    @Environment(\.dynamicTypeSize) private var typeSize
    /// In a drawn landscape the pages have no pane, so the next one cannot show its edge (only a cut word would stand
    /// there): one page is one screen wide and the dots say there is more.
    @Environment(\.pcOnLandscape) private var bare

    public init(items: [Item], pageWidthFraction: CGFloat = 0.86, shown: Item.ID? = nil, @ViewBuilder page: @escaping (Item) -> Page) {
        self.items = items; self.pageWidthFraction = pageWidthFraction; self.shown = shown; self.page = page
    }

    public var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: PC.gap) { ForEach(items) { page($0) } }
        } else {
            VStack(spacing: 12) {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: bare ? 0 : PC.gap) {
                        ForEach(items) { item in
                            page(item).containerRelativeFrame(.horizontal) { w, _ in w * (bare ? 1 : pageWidthFraction) }
                        }
                    }
                    .scrollTargetLayout()
                    .padding(.vertical, 14)   // room for the tiles' shadows
                }
                .contentMargins(.horizontal, bare ? 0 : PC.margin, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $current.hapticPage())
                .scrollIndicators(.hidden)
                .scrollClipDisabled()   // the relief's shadow is longer than the strip: never cut it into an edge
                .padding(.horizontal, -PC.margin)
                .padding(.vertical, -14)
                .pcNarrow()   // a card in a swipe row keeps its width: the next one has to show
                if items.count > 1 {
                    let at = items.firstIndex { $0.id == current } ?? 0
                    PCDots(count: items.count, index: at)
                        // with no edge of the next page in sight, VoiceOver turns the pages here, as on the system's dots
                        .accessibilityElement()
                        .accessibilityLabel("Lapok").accessibilityValue("\(at + 1). lap, összesen \(items.count)")
                        .accessibilityAdjustableAction { turn in
                            let next = turn == .increment ? at + 1 : at - 1
                            if items.indices.contains(next) { withAnimation(PCMotion.component) { current = items[next].id } }
                        }
                        .accessibilityHidden(!bare)
                }
            }
            .onAppear { if current == nil { current = items.first { $0.id == shown }?.id ?? items.first?.id } }   // so the very first swipe is felt too
            .onChange(of: shown) { _, new in if let new, items.contains(where: { $0.id == new }) { current = new } }
        }
    }
}

/// A generated soft-3D object on its plinth. Falls back to a glyph seat when the picture is missing, so a page is
/// right with no artwork at all.
public struct PCObject: View {
    let name: String
    var fallback: String
    var hue: PCHue
    var size: CGFloat
    var plinth: Bool
    public init(_ name: String, fallback: String, hue: PCHue = .action, size: CGFloat = 120, plinth: Bool = true) {
        self.name = name; self.fallback = fallback; self.hue = hue; self.size = size; self.plinth = plinth
    }
    public var body: some View {
        ZStack(alignment: .bottom) {
            if plinth {
                // the plinth: a low glazed disc read mostly through its soft contact shadow, the object standing on it
                ZStack {
                    Ellipse().fill(RadialGradient(colors: [PC.shade(0.22), PC.shade(0)], center: .center,
                                                  startRadius: 0, endRadius: size * 0.42))
                        .frame(width: size * 0.95, height: size * 0.17)
                        .offset(y: size * 0.02)
                    Ellipse().fill(LinearGradient(colors: [PC.tile.opacity(0.9), PC.tileLow.opacity(0.5)],
                                                  startPoint: .top, endPoint: .bottom))
                        .overlay(Ellipse().strokeBorder(PC.rim.opacity(0.7), lineWidth: 1))
                        .frame(width: size * 0.74, height: size * 0.13)
                }
            }
            Group {
                if PCObject.exists(name) {
                    Image(name, bundle: .main).resizable().scaledToFit()
                } else {
                    PCGlyphSeat(fallback, hue: hue, size: size * 0.62, centered: true)
                }
            }
            // stand on the plinth: wide objects sit at the bottom of their square, not floating in its middle
            .frame(width: size, height: size, alignment: .bottom)
            .padding(.bottom, plinth ? size * 0.055 : 0)
        }
        .frame(width: size, height: size * (plinth ? 1.12 : 1))
        .accessibilityHidden(true)
    }

    static func exists(_ name: String) -> Bool {
        #if canImport(UIKit)
        return UIImage(named: name, in: .main, with: nil) != nil
        #else
        return false
        #endif
    }
}
