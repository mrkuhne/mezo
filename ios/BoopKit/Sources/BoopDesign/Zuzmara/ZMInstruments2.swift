import SwiftUI

// Atlas · Zúzmara — the reference's remaining elements (slice 4, mezo-r36n9.439): the mountain ridge with its ring, the
// 24-hour clock face, the breathing lantern, barcode tickets with page dots, the segmented control with its inset card,
// and the round window with the gym kit list. Built from the existing kit only; every drawing here is decorative and
// hidden from VoiceOver, the tile that hosts it carries the words.

// MARK: - ridge

/// Atlas's predicted energy for the day as a mountain ridge: a frost profile with a hairline crest, the „most" marker
/// (hairline and a dot on the crest), and the day's check-ins as dots on the crest. `hourly` is the brief's 0…1 values
/// from 06:00 to 24:00 (`EnergyCurveGeometry`); without a curve nothing is drawn (never an invented one).
public struct ZMRidge: View {
    public struct Dot: Identifiable, Equatable, Sendable {
        public let id: String
        /// Fractional hour of the day (14:02 → 14.03).
        public let hour: Double
        public init(id: String, hour: Double) { self.id = id; self.hour = hour }
    }

    let hourly: [Double]
    let now: Double?
    let dots: [Dot]
    let height: CGFloat
    @Environment(\.zmOnSlate) private var onSlate
    @Environment(\.zmTopic) private var topic
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false

    public init(hourly: [Double], now: Double? = nil, dots: [Dot] = [], height: CGFloat = 96) {
        self.hourly = hourly; self.now = now; self.dots = dots; self.height = height
    }

    private static let labelHeight: CGFloat = 16

    public var body: some View {
        VStack(spacing: 6) {
            GeometryReader { g in plot(g.size) }
                .frame(height: height)
            axis
        }
        .accessibilityHidden(true)
        .onAppear { withAnimation(ZMMotion.resolve(ZMMotion.chart, reduce: reduce)) { shown = true } }
    }

    private func point(hour: Double, in size: CGSize) -> CGPoint {
        let lvl = EnergyCurveGeometry.predicted(hourly, at: hour) ?? 0
        return CGPoint(x: EnergyCurveGeometry.x(hour: hour, width: size.width),
                       y: EnergyCurveGeometry.y(level: lvl, height: size.height))
    }

    private func crest(_ size: CGSize) -> Path {
        var p = Path()
        var last = CGPoint.zero
        // one vertex per hour (round 2: straight segments, the silhouette of a range)
        let n = hourly.count
        func at(_ i: Int) -> CGPoint { point(hour: min(EnergyCurveGeometry.startHour + Double(i), EnergyCurveGeometry.endHour), in: size) }
        for i in 0..<n {
            let pt = at(i)
            if i == 0 { p.move(to: pt); last = pt; continue }
            if ZMLook.classic { p.addLine(to: pt) } else {   // round 3: the day as one calm wave
                let before = i > 1 ? at(i - 2) : last, after = i + 1 < n ? at(i + 1) : pt
                p.addCurve(to: pt, control1: CGPoint(x: last.x + (pt.x - before.x) / 6, y: last.y + (pt.y - before.y) / 6),
                           control2: CGPoint(x: pt.x - (after.x - last.x) / 6, y: pt.y - (after.y - last.y) / 6))
            }
            last = pt
        }
        return p
    }

    @ViewBuilder private func plot(_ size: CGSize) -> some View {
        let line = crest(size)
        let ink = ZM.accent(onSlate: onSlate, topic: topic)
        ZStack(alignment: .topLeading) {
            // the quiet hour guides
            ForEach([12.0, 18.0], id: \.self) { h in
                Rectangle().fill(ZM.hairline).frame(width: 1, height: size.height)
                    .offset(x: EnergyCurveGeometry.x(hour: h, width: size.width))
            }
            Path { p in
                p.addPath(line)
                if let last = line.currentPoint {
                    p.addLine(to: CGPoint(x: last.x, y: size.height))
                    p.addLine(to: CGPoint(x: 0, y: size.height))
                    p.closeSubpath()
                }
            }
            .fill(LinearGradient(colors: topic.map { [$0.ink.opacity(0.30), $0.ink.opacity(0.03)] } ?? [ZM.frost.opacity(onSlate ? 0.5 : 0.95), ZM.frost.opacity(0.08)],
                                 startPoint: .top, endPoint: .bottom))
            .mask(alignment: .leading) {
                Rectangle().frame(width: shown ? size.width : 0)
            }
            line.trim(from: 0, to: shown ? 1 : 0)
                .stroke(ink, style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .round))
            if let now, (EnergyCurveGeometry.startHour...EnergyCurveGeometry.endHour).contains(now) {
                let p = point(hour: now, in: size)
                Rectangle().fill(ink.opacity(0.55)).frame(width: 1, height: max(size.height - p.y, 0))
                    .offset(x: p.x, y: p.y)
                ZStack {
                    Circle().fill(ZM.milk).frame(width: 13, height: 13)
                    Circle().fill(ink).frame(width: 7, height: 7)
                }
                .offset(x: p.x - 6.5, y: p.y - 6.5)
            }
            ForEach(dots) { d in
                let p = point(hour: d.hour, in: size)
                Circle().fill(ZM.ink(.primary, onSlate: onSlate))
                    .overlay(Circle().strokeBorder(ZM.milk, lineWidth: 1.5))
                    .frame(width: 9, height: 9)
                    .offset(x: p.x - 4.5, y: p.y - 4.5)
            }
        }
    }

    private var axis: some View {
        GeometryReader { g in
            ZStack(alignment: .topLeading) {
                ForEach([6, 12, 18, 24], id: \.self) { h in
                    let x = EnergyCurveGeometry.x(hour: Double(h), width: g.size.width)
                    Text("\(h)").font(.caption2.monospacedDigit()).zmInk(.tertiary)
                        .fixedSize()
                        .position(x: min(max(x, 8), g.size.width - 8), y: Self.labelHeight / 2)
                }
            }
        }
        .frame(height: Self.labelHeight)
    }
}

// MARK: - clock face

/// A 24-hour clock face with a tick ring: 0 at the top, hour numerals 0 · 6 · 12 · 18, the night as an arc from bedtime
/// to wake time (it may cross midnight) and a needle on the wake time. Hours are fractional (23:10 → 23.17).
public struct ZMClockFace: View {
    let bed: Double?
    let wake: Double?
    let size: CGFloat
    @Environment(\.zmOnSlate) private var onSlate
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false

    public init(bed: Double?, wake: Double?, size: CGFloat = 124) { self.bed = bed; self.wake = wake; self.size = size }

    private var lit: Color { ZM.ink(.primary, onSlate: onSlate) }
    private var dim: Color { onSlate ? ZM.onSlate2.opacity(0.4) : ZM.frost }

    private func angle(_ hour: Double) -> Angle { .degrees(hour / 24 * 360 - 90) }

    public var body: some View {
        let arcR = size / 2 - 17
        ZStack {
            ZMHourTicks().stroke(dim, style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
            if let bed, let wake {
                // the night, drawn clockwise from bedtime to wake
                ZMClockArc(from: bed / 24, to: wake / 24, progress: shown ? 1 : 0)
                    .stroke(lit.opacity(0.9), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .padding(17)
                Circle().fill(lit).frame(width: 6, height: 6)
                    .offset(x: cos(angle(bed).radians) * arcR, y: sin(angle(bed).radians) * arcR)
                    .opacity(shown ? 1 : 0)
            }
            ForEach([0, 6, 12, 18], id: \.self) { h in
                let r = size / 2 - 44
                Text("\(h)").font(.system(size: max(9, size * 0.08), weight: .medium).monospacedDigit())
                    .zmInk(.secondary)
                    .offset(x: cos(angle(Double(h)).radians) * r, y: sin(angle(Double(h)).radians) * r)
            }
            if let wake {
                ZMNeedle(angle: angle(wake), from: size * 0.36, length: size / 2 - 9)
                    .stroke(lit, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                    .opacity(shown ? 1 : 0)
                Circle().fill(lit).frame(width: 7, height: 7)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .onAppear { withAnimation(ZMMotion.resolve(ZMMotion.chart, reduce: reduce)) { shown = true } }
    }
}

private struct ZMHourTicks: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        for i in 0..<24 {
            let a = Double(i) / 24 * 2 * .pi - .pi / 2
            let len: CGFloat = i % 6 == 0 ? 10 : 5.5
            p.move(to: CGPoint(x: c.x + cos(a) * (r - len), y: c.y + sin(a) * (r - len)))
            p.addLine(to: CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r))
        }
        return p
    }
}

private struct ZMClockArc: Shape {
    var from: Double
    var to: Double
    var progress: Double
    var animatableData: Double { get { progress } set { progress = newValue } }
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        let start = from * 360 - 90
        var sweep = (to - from) * 360
        if sweep <= 0 { sweep += 360 }
        var p = Path()
        p.addArc(center: c, radius: r, startAngle: .degrees(start), endAngle: .degrees(start + sweep * progress), clockwise: false)
        return p
    }
}

private struct ZMNeedle: Shape {
    let angle: Angle
    var from: CGFloat = 0
    let length: CGFloat
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        var p = Path()
        p.move(to: CGPoint(x: c.x + cos(angle.radians) * from, y: c.y + sin(angle.radians) * from))
        p.addLine(to: CGPoint(x: c.x + cos(angle.radians) * length, y: c.y + sin(angle.radians) * length))
        return p
    }
}

// MARK: - lantern

/// A glowing round button that breathes (a 4 s scale and glow loop; under Reduce Motion the glow still breathes and the
/// scale holds still). It sits on a slate tile; `title` is the VoiceOver label.
public struct ZMLantern: View {
    let title: String
    let glyph: ZMGlyph
    let size: CGFloat
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var breathe = false

    public init(_ title: String, glyph: ZMGlyph = .pen, size: CGFloat = 88, action: @escaping () -> Void) {
        self.title = title; self.glyph = glyph; self.size = size; self.action = action
    }

    public var body: some View {
        Button(action: action) {
            ZStack {
                // the halo
                Circle()
                    .fill(RadialGradient(colors: [ZM.onSlate.opacity(breathe ? 0.50 : 0.26), .clear],
                                         center: .center, startRadius: size * 0.30, endRadius: size * 0.92))
                    .frame(width: size * 1.8, height: size * 1.8)
                // the ring and the lit disc
                Circle().strokeBorder(ZM.onSlate.opacity(breathe ? 0.60 : 0.32), lineWidth: 1.2)
                    .frame(width: size * 1.22, height: size * 1.22)
                Circle()
                    .fill(LinearGradient(colors: [ZM.onSlate, ZM.onSlate.opacity(0.82)], startPoint: .top, endPoint: .bottom))
                    .frame(width: size, height: size)
                    .shadow(color: ZM.onSlate.opacity(breathe ? 0.55 : 0.28), radius: breathe ? 18 : 9)
                ZMGlyphView(glyph, size: size * 0.32, weight: 1.7).foregroundStyle(ZM.slateA)
            }
            .scaleEffect(breathe && !reduce ? 1.045 : 1)
            // the layout is the ring's size; the halo spills softly past it
            .frame(width: size * 1.25, height: size * 1.25)
            .contentShape(Circle())
        }
        .buttonStyle(ZMPressStyle())
        .accessibilityLabel(title)
        .onAppear {
            withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: true)) { breathe = true }
        }
    }
}

// MARK: - barcode

/// A real EAN barcode drawn from its digits (EAN-13, 12-digit UPC-A as EAN-13, EAN-8); any other length is drawn as a
/// plain digit-by-digit pattern. Decorative: hidden from VoiceOver.
public struct ZMBarcode: View {
    let digits: String
    let showsDigits: Bool
    public init(_ code: String, showsDigits: Bool = true) {
        digits = code.filter(\.isNumber); self.showsDigits = showsDigits
    }

    private static let left = ["0001101", "0011001", "0010011", "0111101", "0100011", "0110001", "0101111", "0111011", "0110111", "0001011"]
    private static let right = left.map { String($0.map { $0 == "0" ? "1" : "0" }) }
    private static let gCode = right.map { String($0.reversed()) }
    private static let parity = ["LLLLLL", "LLGLGG", "LLGGLG", "LLGGGL", "LGLLGG", "LGGLLG",
                                 "LGGGLL", "LGLGLG", "LGLGGL", "LGGLGL"]

    /// The module string (1 = bar) for the digits.
    static func modules(_ raw: String) -> [Bool] {
        let d = raw.compactMap { $0.wholeNumberValue }
        guard !d.isEmpty else { return [] }
        var s = "101"
        switch d.count {
        case 13, 12:
            let e = d.count == 12 ? [0] + d : d
            let pat = Array(parity[e[0]])
            for i in 0..<6 { s += pat[i] == "L" ? left[e[i + 1]] : gCode[e[i + 1]] }
            s += "01010"
            for i in 7..<13 { s += right[e[i]] }
        case 8:
            for i in 0..<4 { s += left[d[i]] }
            s += "01010"
            for i in 4..<8 { s += right[d[i]] }
        default:
            for x in d { s += left[x] }
        }
        s += "101"
        return s.map { $0 == "1" }
    }

    public var body: some View {
        VStack(spacing: 3) {
            GeometryReader { g in
                let m = Self.modules(digits)
                let w = m.isEmpty ? 0 : g.size.width / CGFloat(m.count)
                Path { p in
                    var i = 0
                    while i < m.count {
                        if m[i] {
                            var j = i
                            while j < m.count, m[j] { j += 1 }
                            p.addRect(CGRect(x: CGFloat(i) * w, y: 0, width: CGFloat(j - i) * w, height: g.size.height))
                            i = j
                        } else { i += 1 }
                    }
                }
                .fill(ZM.ink)
                .opacity(0.82)
            }
            if showsDigits {
                Text(digits).font(.system(size: 9, weight: .regular).monospaced()).foregroundStyle(ZM.ink3)
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A ticket's outline: a rounded card with two half-round notches on the sides at `notchY`.
private struct ZMTicketShape: Shape {
    var notchY: CGFloat
    var radius: CGFloat = ZM.radiusSmall
    var notch: CGFloat = 8
    func path(in rect: CGRect) -> Path {
        var p = Path(roundedRect: rect, cornerRadius: radius, style: .continuous)
        let y = min(max(notchY, radius + notch), rect.height - radius - notch)
        p.addEllipse(in: CGRect(x: rect.minX - notch, y: y - notch, width: notch * 2, height: notch * 2))
        p.addEllipse(in: CGRect(x: rect.maxX - notch, y: y - notch, width: notch * 2, height: notch * 2))
        return p
    }
}

private struct ZMTicketSplitKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// One ticket card: a title with its small detail over a perforation, and under it the drawn barcode of the item's real
/// digits — or, with none, the kit glyph. The whole card is one button.
public struct ZMBarcodeTicket: View {
    public struct Item: Identifiable, Hashable, Sendable {
        public let id: String
        public let title: String
        public let detail: String
        public let barcode: String?
        public let glyph: ZMGlyph
        public init(id: String, title: String, detail: String, barcode: String? = nil, glyph: ZMGlyph = .etel) {
            self.id = id; self.title = title; self.detail = detail; self.barcode = barcode; self.glyph = glyph
        }
    }

    let item: Item
    let hint: String
    let action: () -> Void
    @State private var split: CGFloat = 96

    public init(_ item: Item, hint: String = "", action: @escaping () -> Void) {
        self.item = item; self.hint = hint; self.action = action
    }

    private var code: String? {
        let d = item.barcode?.filter(\.isNumber) ?? ""
        return d.isEmpty ? nil : d
    }

    public var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .top, spacing: 8) {
                        Text(item.title).font(.subheadline.weight(.semibold)).zmInk(.primary)
                            .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        ZMGlyphView(.chevron, size: 12, weight: 1.8).zmInk(.tertiary).padding(.top, 3)
                    }
                    Text(item.detail).font(.caption).zmInk(.secondary)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 14)
                .frame(minHeight: 78, alignment: .topLeading)
                .background(GeometryReader { g in Color.clear.preference(key: ZMTicketSplitKey.self, value: g.size.height) })
                // the perforation
                Line().stroke(ZM.frost, style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                    .frame(height: 1).padding(.horizontal, 12)
                Group {
                    if let code {
                        ZMBarcode(code).frame(height: 54)
                    } else {
                        ZMGlyphView(item.glyph, size: 30, weight: 1.3).zmInk(.tertiary)
                            .frame(maxWidth: .infinity).frame(height: 54)
                    }
                }
                .padding(.horizontal, 18).padding(.vertical, 12)
            }
            .background {
                ZMTicketShape(notchY: split)
                    .fill(ZM.milk, style: FillStyle(eoFill: true))
                    .overlay { ZMTicketShape(notchY: split).stroke(ZM.hairline, lineWidth: 1) }
                    .shadow(color: ZM.milkShade, radius: 6, y: 2)
            }
            .onPreferenceChange(ZMTicketSplitKey.self) { split = $0 + 0.5 }
            .contentShape(.rect(cornerRadius: ZM.radiusSmall))
        }
        .buttonStyle(ZMPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.title). \(item.detail)")
        .accessibilityHint(hint)
        .accessibilityAddTraits(.isButton)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path(); p.move(to: CGPoint(x: rect.minX, y: rect.midY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)); return p
        }
    }
}

/// A horizontally swipeable row of tickets with page dots under it. Never put it inside a card: it sits bare under its
/// section head and may scroll to the screen's edges.
public struct ZMTicketRow: View {
    let items: [ZMBarcodeTicket.Item]
    let hint: String
    let onOpen: (ZMBarcodeTicket.Item) -> Void
    @State private var position: String?
    @Environment(\.dynamicTypeSize) private var type

    public init(_ items: [ZMBarcodeTicket.Item], hint: String = "", onOpen: @escaping (ZMBarcodeTicket.Item) -> Void) {
        self.items = items; self.hint = hint; self.onOpen = onOpen
    }

    private var index: Int { items.firstIndex { $0.id == position } ?? 0 }

    public var body: some View {
        VStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: ZM.gap) {
                    ForEach(items) { item in
                        ZMBarcodeTicket(item, hint: hint) { onOpen(item) }
                            .containerRelativeFrame(.horizontal) { w, _ in items.count == 1 ? w : w * (type.isAccessibilitySize ? 0.9 : 0.74) }
                            .id(item.id)
                    }
                }
                .scrollTargetLayout()
                .padding(.vertical, 8)   // room for the tickets' shadow
            }
            .scrollClipDisabled()
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $position)
            .padding(.vertical, -8)
            if items.count > 1 {
                HStack(spacing: 7) {
                    ForEach(items.indices, id: \.self) { i in
                        Circle().fill(i == index ? ZM.glacier : ZM.frost).frame(width: i == index ? 7 : 6, height: i == index ? 7 : 6)
                    }
                }
                .animation(ZMMotion.tap, value: index)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(index + 1). tétel a(z) \(items.count) közül")
            }
        }
    }
}

// MARK: - segment + inset card

/// A segmented control: equal segments in a capsule track, the chosen one lit. On a slate tile it switches to the
/// on-slate inks. Each segment is a VoiceOver button with the selected trait.
public struct ZMSegment: View {
    let options: [String]
    @Binding var selection: Int
    @Environment(\.zmOnSlate) private var onSlate
    @Namespace private var ns

    public init(_ options: [String], selection: Binding<Int>) { self.options = options; _selection = selection }

    public var body: some View {
        HStack(spacing: 2) {
            ForEach(options.indices, id: \.self) { i in
                let on = i == selection
                Button { withAnimation(ZMMotion.component) { selection = i } } label: {
                    Text(options[i]).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                        .foregroundStyle(on ? (onSlate ? ZM.slateA : ZM.onSlate) : ZM.ink(.secondary, onSlate: onSlate))
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background {
                            if on { Capsule().fill(onSlate ? ZM.onSlate : ZM.glacier).matchedGeometryEffect(id: "seg", in: ns) }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(3)
        .background(Capsule().fill(onSlate ? Color.white.opacity(0.14) : ZM.sunk))
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// A milk card nested inside a slate tile (the reference's light card in a dark one): the inks switch back to milk.
public struct ZMInsetCard<Content: View>: View {
    let padding: CGFloat
    let content: Content
    public init(padding: CGFloat = 14, @ViewBuilder content: () -> Content) { self.padding = padding; self.content = content() }
    public var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background {
                RoundedRectangle(cornerRadius: ZM.radiusSmall, style: .continuous).fill(ZM.milk)
                    .shadow(color: .black.opacity(0.14), radius: 6, y: 2)
            }
            .environment(\.zmOnSlate, false)
    }
}

// MARK: - gear glyphs + round window

/// The gym kit as thin line drawings on the glyph grid (our own, like `ZMGlyph`).
public enum ZMGear: String, CaseIterable, Sendable {
    case barbell, dumbbell, kettlebell, cable, machine, smith, bench, pullup, specialty
}

public struct ZMGearShape: Shape {
    let gear: ZMGear
    public init(_ gear: ZMGear) { self.gear = gear }
    public func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 24
        let ox = rect.midX - 12 * s, oy = rect.midY - 12 * s
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }
        var p = Path()
        func line(_ a: (CGFloat, CGFloat), _ b: (CGFloat, CGFloat)) { p.move(to: pt(a.0, a.1)); p.addLine(to: pt(b.0, b.1)) }
        switch gear {
        case .barbell:
            line((2.5, 12), (21.5, 12))
            line((6, 7.5), (6, 16.5)); line((9, 9.5), (9, 14.5)); line((18, 7.5), (18, 16.5)); line((15, 9.5), (15, 14.5))
        case .dumbbell:
            line((8, 12), (16, 12))
            line((5.5, 7.5), (5.5, 16.5)); line((8, 9), (8, 15)); line((18.5, 7.5), (18.5, 16.5)); line((16, 9), (16, 15))
            line((3, 10.5), (3, 13.5)); line((21, 10.5), (21, 13.5))
        case .kettlebell:
            p.addEllipse(in: CGRect(x: ox + 5.5 * s, y: oy + 9 * s, width: 13 * s, height: 11.5 * s))
            p.move(to: pt(8.6, 10.4))
            p.addCurve(to: pt(15.4, 10.4), control1: pt(7.4, 2.6), control2: pt(16.6, 2.6))
        case .cable:
            p.addEllipse(in: CGRect(x: ox + 9 * s, y: oy + 3 * s, width: 6 * s, height: 6 * s))
            line((12, 9), (12, 17)); line((8.5, 17.5), (15.5, 17.5))
            line((12, 3), (12, 2))
            line((4, 4), (4, 21)); line((20, 4), (20, 21))
        case .machine:
            line((4, 3.5), (20, 3.5)); line((6, 3.5), (6, 21)); line((18, 3.5), (18, 21))
            line((9, 8), (15, 8)); line((9, 12), (15, 12)); line((9, 16), (15, 16)); line((12, 3.5), (12, 8))
        case .smith:
            line((6, 2.5), (6, 21.5)); line((18, 2.5), (18, 21.5))
            line((2.5, 14), (21.5, 14))
            p.addEllipse(in: CGRect(x: ox + 4.2 * s, y: oy + 12.2 * s, width: 3.6 * s, height: 3.6 * s))
            p.addEllipse(in: CGRect(x: ox + 16.2 * s, y: oy + 12.2 * s, width: 3.6 * s, height: 3.6 * s))
        case .bench:
            p.addRoundedRect(in: CGRect(x: ox + 6 * s, y: oy + 11 * s, width: 14 * s, height: 3.5 * s),
                             cornerSize: CGSize(width: 1.5 * s, height: 1.5 * s))
            line((8, 14.5), (8, 20)); line((18, 14.5), (18, 20)); line((6, 11), (3.5, 6.5)); line((3.5, 6.5), (8, 5))
        case .pullup:
            line((3, 4.5), (21, 4.5)); line((4, 4.5), (4, 21)); line((20, 4.5), (20, 21))
            line((9, 4.5), (9, 9)); line((15, 4.5), (15, 9)); p.addEllipse(in: CGRect(x: ox + 9.5 * s, y: oy + 10 * s, width: 5 * s, height: 5 * s))
        case .specialty:
            p.addEllipse(in: CGRect(x: ox + 3.5 * s, y: oy + 3.5 * s, width: 17 * s, height: 17 * s))
            p.addEllipse(in: CGRect(x: ox + 9 * s, y: oy + 9 * s, width: 6 * s, height: 6 * s))
        }
        return p
    }
}

public struct ZMGearView: View {
    let gear: ZMGear
    let size: CGFloat
    public init(_ gear: ZMGear, size: CGFloat = 22) { self.gear = gear; self.size = size }
    public var body: some View {
        ZMGearShape(gear).stroke(style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size).accessibilityHidden(true)
    }
}

/// A circular window onto a drawn winter gym — a barbell on the floor in front of pines and a ridge — and, under it, the
/// gym kit as rows with drawn line glyphs. The window is decorative; every row is one VoiceOver element.
public struct ZMRoundWindow: View {
    public struct Row: Identifiable, Equatable, Sendable {
        public let id: String
        public let title: String
        public let detail: String?
        public let gear: ZMGear
        public let on: Bool
        public init(id: String, title: String, detail: String? = nil, gear: ZMGear, on: Bool = true) {
            self.id = id; self.title = title; self.detail = detail; self.gear = gear; self.on = on
        }
    }

    let rows: [Row]
    let windowSize: CGFloat

    public init(rows: [Row], windowSize: CGFloat = 132) { self.rows = rows; self.windowSize = windowSize }

    public var body: some View {
        VStack(spacing: 12) {
            ZMGymWindowArt()
                .frame(width: windowSize, height: windowSize)
                .clipShape(Circle())
                .overlay { Circle().strokeBorder(ZM.milk, lineWidth: 4) }
                .overlay { Circle().inset(by: 4).strokeBorder(ZM.hairline, lineWidth: 1) }
                .shadow(color: ZM.milkShade, radius: 8, y: 3)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            if !rows.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { i, r in
                        if i > 0 { Rectangle().fill(ZM.hairline).frame(height: 1) }
                        row(r)
                    }
                }
            }
        }
    }

    private func row(_ r: Row) -> some View {
        HStack(spacing: 12) {
            ZMGearView(r.gear, size: 22).foregroundStyle(r.on ? ZM.glacier : ZM.ink3)
                .frame(width: 38, height: 38).background(Circle().fill(r.on ? ZM.glacierSoft : ZM.sunk))
            VStack(alignment: .leading, spacing: 1) {
                Text(r.title).font(.subheadline.weight(.medium)).zmInk(r.on ? .primary : .tertiary)
                    .fixedSize(horizontal: false, vertical: true)
                if let d = r.detail { Text(d).font(.caption).zmInk(.tertiary).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 4)
        }
        .padding(.vertical, 7)
        .frame(minHeight: 44)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([r.title, r.detail].compactMap { $0 }.joined(separator: ", "))
    }
}

/// The drawn motif: dusk sky, two ridges, pines, a snowy floor with a barbell and a dumbbell, a window cross.
private struct ZMGymWindowArt: View {
    private let sky = [Color.vk(ZM.hex(0x1B2C3F), light: ZM.hex(0xB9D0E3)), Color.vk(ZM.hex(0x4A6783), light: ZM.hex(0xEAF3F9))]
    private let far = Color.vk(ZM.hex(0x5C7A96), light: ZM.hex(0xA7C0D4))
    private let near = Color.vk(ZM.hex(0x3F5A74), light: ZM.hex(0x84A3BC))
    private let pine = Color.vk(ZM.hex(0x1A2C3E), light: ZM.hex(0x35526B))
    private let floor = Color.vk(ZM.hex(0x0F1B27), light: ZM.hex(0x2B4760))
    private let iron = Color.vk(ZM.hex(0xBFD5E6), light: ZM.hex(0xEAF2F8))

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: sky, startPoint: .top, endPoint: .bottom)
                Circle().fill(.white.opacity(0.85)).frame(width: w * 0.13).offset(x: w * 0.66, y: h * 0.18)
                Ridge(points: [(0, 0.60), (0.18, 0.46), (0.30, 0.54), (0.50, 0.30), (0.66, 0.50), (0.82, 0.40), (1, 0.55)])
                    .fill(far)
                Ridge(points: [(0, 0.70), (0.2, 0.60), (0.4, 0.68), (0.62, 0.55), (0.84, 0.66), (1, 0.62)])
                    .fill(near)
                Pines().fill(pine)
                // the floor
                Rectangle().fill(floor).frame(height: h * 0.27).offset(y: h * 0.73)
                // a barbell lying on it
                Path { p in
                    let y = h * 0.86
                    p.move(to: CGPoint(x: w * 0.14, y: y)); p.addLine(to: CGPoint(x: w * 0.86, y: y))
                    for (x, ht) in [(0.26, 0.17), (0.31, 0.12), (0.74, 0.17), (0.69, 0.12)] {
                        p.move(to: CGPoint(x: w * x, y: y - h * ht / 2)); p.addLine(to: CGPoint(x: w * x, y: y + h * ht / 2))
                    }
                }
                .stroke(iron, style: StrokeStyle(lineWidth: max(2, w * 0.022), lineCap: .round))
                // the window's cross
                Path { p in
                    p.move(to: CGPoint(x: w / 2, y: 0)); p.addLine(to: CGPoint(x: w / 2, y: h * 0.73))
                    p.move(to: CGPoint(x: 0, y: h * 0.40)); p.addLine(to: CGPoint(x: w, y: h * 0.40))
                }
                .stroke(.white.opacity(0.32), lineWidth: 1.5)
            }
        }
    }

    private struct Ridge: Shape {
        let points: [(CGFloat, CGFloat)]
        func path(in rect: CGRect) -> Path {
            var p = Path()
            for (i, q) in points.enumerated() {
                let pt = CGPoint(x: rect.minX + q.0 * rect.width, y: rect.minY + q.1 * rect.height)
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY)); p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY)); p.closeSubpath()
            return p
        }
    }

    private struct Pines: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path()
            for (x, base, ht) in [(0.12, 0.76, 0.30), (0.22, 0.78, 0.22), (0.80, 0.77, 0.28), (0.90, 0.79, 0.20), (0.70, 0.78, 0.18)] as [(CGFloat, CGFloat, CGFloat)] {
                let cx = rect.minX + x * rect.width, by = rect.minY + base * rect.height
                let ph = ht * rect.height, pw = ph * 0.42
                for t in 0..<3 {
                    let top = by - ph + CGFloat(t) * ph * 0.26
                    let bottom = by - ph * 0.30 * CGFloat(2 - t) * 0.5 - ph * 0.04 * CGFloat(2 - t)
                    let half = pw * (0.45 + 0.28 * CGFloat(t))
                    p.move(to: CGPoint(x: cx, y: top))
                    p.addLine(to: CGPoint(x: cx + half, y: bottom + ph * 0.28))
                    p.addLine(to: CGPoint(x: cx - half, y: bottom + ph * 0.28))
                    p.closeSubpath()
                }
            }
            return p
        }
    }
}
