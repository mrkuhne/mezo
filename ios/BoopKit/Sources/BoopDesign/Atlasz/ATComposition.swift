import SwiftUI

// Living Atlas — the composition system (mezo-r36n9.415, owner decision 2026-12-13). A screen is not a stack of
// similar cards: it is composed from five primitives, each with one job. This file holds the shared, reusable part
// of each; the rules of use are in docs/superpowers/research/boop-arculat/14-living-atlas-kompozicios-rendszer.md.
//
//   1 Floating Instruments          — `ATInstrumentRow`, `ATInstrument`, `ATInstrumentNote`
//   2 Narrative Surfaces            — `atNarrative(_:lean:art:)`, `ATRule`, `ATVeil`, `ATChipRow`
//   3 Illustrated Interactive Cards — `atCard(_:radius:art:)` (ATSurface.swift)
//   4 Organic Bento                 — `ATBento`, `atTile(_:lean:padding:art:)`, `ATLean`
//   5 Fluid Canvas                  — `ATCanvasHead`, `ATCanvasTexture`, `ATThread`, `atSettle(_:)`

/// The five composition primitives of the Living Atlas.
public enum ATPrimitive: String, CaseIterable, Identifiable, Sendable {
    /// Standalone gauges on the page's ground: the few numbers the screen exists for.
    case instrument
    /// A highlighted, illustrated surface with a voice: it says one thing and offers one way on.
    case narrative
    /// A functional card the user works with: it opens, swipes, records. Carousels are made of these.
    case card
    /// Data that belongs together, grouped as tiles of uneven size that lean toward each other.
    case bento
    /// Graphs, timelines and processes drawn into the page's ground, with no container.
    case canvas

    public var id: String { rawValue }

    /// The primitive's name as the owner gave it.
    public var name: String {
        switch self {
        case .instrument: "Floating Instruments"
        case .narrative: "Narrative Surfaces"
        case .card: "Illustrated Interactive Cards"
        case .bento: "Organic Bento"
        case .canvas: "Fluid Canvas"
        }
    }

    /// Does it bring a surface of its own (a fill, an edge, a shadow)? Instruments and the canvas stand on the
    /// page's ground: what they show must read on the ground in both colour modes.
    public var hasSurface: Bool { self == .narrative || self == .card || self == .bento }
}

// MARK: - Touch

extension View {
    /// Widens a control's touch area without changing how it looks or where it sits, so that every control answers
    /// on at least 44 × 44 pt. Goes on the button's *label*, with the points missing on each side.
    public func atTouch(vertical: CGFloat = 0, horizontal: CGFloat = 0) -> some View {
        self.padding(.vertical, vertical).padding(.horizontal, horizontal)
            .contentShape(Rectangle())
            .padding(.vertical, -vertical).padding(.horizontal, -horizontal)
    }
}

// MARK: - 1 · Floating Instruments

/// A row of instruments standing on the page's ground: no container, equal columns, one line, tops aligned.
/// Two to four instruments; a fifth belongs in a bento group or on its own page.
public struct ATInstrumentRow<Content: View>: View {
    private let spacing: CGFloat
    private let content: Content
    public init(spacing: CGFloat = 4, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }
    public var body: some View { HStack(alignment: .top, spacing: spacing) { content } }
}

/// One instrument with its labels outside: the dial, its name under it, then one quiet line. The whole column is
/// one touch target and one accessibility element when the caller wraps it in a button.
public struct ATInstrument<Dial: View, Note: View>: View {
    private let name: String
    private let dial: Dial
    private let note: Note
    public init(_ name: String, @ViewBuilder dial: () -> Dial, @ViewBuilder note: () -> Note) {
        self.name = name
        self.dial = dial()
        self.note = note()
    }
    public var body: some View {
        VStack(spacing: 10) {
            dial
            VStack(spacing: 2) {
                Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
                note
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// The quiet line under an instrument's name: two lines at most, centred.
public struct ATInstrumentNote: View {
    private let text: String
    public init(_ text: String) { self.text = text }
    public var body: some View {
        Text(text).font(.caption).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
            .lineLimit(2).fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - 2 · Narrative Surfaces

extension View {
    /// A narrative surface: a deep or tinted illustrated surface that carries one message and one way on. Its art is
    /// clipped to it; a deep one reads in chalk. At most two deep ones on a screen.
    public func atNarrative<Art: View>(_ kind: ATSurfaceKind = .deepPetrol, lean: ATLean = .none,
                                       @ViewBuilder art: @escaping () -> Art) -> some View {
        atCard(kind, corners: lean == .none ? ATLean.narrative : lean.corners, art: art)
    }
}

/// The fine rule that stands where a box inside a surface would: a hairline that fades out toward both ends.
/// One box never sits inside another; a second thought on the same surface gets this line above it.
public struct ATRule: View {
    private let onDeep: Bool
    public init(onDeep: Bool = false) { self.onDeep = onDeep }
    public var body: some View {
        let ink: Color = onDeep ? .white.opacity(0.34) : VK.ink.opacity(0.22)
        LinearGradient(stops: [.init(color: ink.opacity(0), location: 0), .init(color: ink, location: 0.14),
                               .init(color: ink, location: 0.86), .init(color: ink.opacity(0), location: 1)],
                       startPoint: .leading, endPoint: .trailing)
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}

/// The eyebrow of a surface: its chips side by side while they fit, under each other when they do not — a chip is
/// never shortened. Chips are labels, not reading text: they stop growing at the second accessibility step.
public struct ATChipRow<Content: View>: View {
    private let spacing: CGFloat
    private let content: Content
    public init(spacing: CGFloat = 8, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }
    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: spacing) { content; Spacer(minLength: 0) }
            VStack(alignment: .leading, spacing: 6) { content }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }
}

/// A veil of shade in the lit corner of a deep surface. A deep surface is lit from its top leading corner; small
/// type that stands there (an eyebrow, a label) would fall under 4.5 : 1. The veil brings that corner back down to
/// the surface's own depth, so chalk reads there as it does everywhere else on it.
public struct ATVeil: View {
    private let corner: UnitPoint
    private let strength: Double
    private let radius: CGFloat
    public init(_ corner: UnitPoint = .topLeading, strength: Double = 0.30, radius: CGFloat = 320) {
        self.corner = corner
        self.strength = strength
        self.radius = radius
    }
    public var body: some View {
        RadialGradient(colors: [.black.opacity(strength), .black.opacity(strength * 0.55), .clear],
                       center: corner, startRadius: 0, endRadius: radius)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - 4 · Organic Bento

/// Which way a tile leans: the corners that face its neighbour are tight, the outer ones generous.
public enum ATLean: Sendable, Equatable {
    case none, leading, trailing, top, bottom

    public var corners: RectangleCornerRadii {
        let big: CGFloat = 30, small: CGFloat = 12, mid: CGFloat = 24
        return switch self {
        case .none: RectangleCornerRadii(topLeading: mid, bottomLeading: mid, bottomTrailing: mid, topTrailing: mid)
        case .leading: RectangleCornerRadii(topLeading: big, bottomLeading: big, bottomTrailing: small, topTrailing: small)
        case .trailing: RectangleCornerRadii(topLeading: small, bottomLeading: small, bottomTrailing: big, topTrailing: big)
        case .top: RectangleCornerRadii(topLeading: big, bottomLeading: small, bottomTrailing: small, topTrailing: big)
        case .bottom: RectangleCornerRadii(topLeading: small, bottomLeading: big, bottomTrailing: big, topTrailing: small)
        }
    }

    /// A narrative surface that leans nowhere: the hero radius on every corner.
    static let narrative = RectangleCornerRadii(topLeading: 26, bottomLeading: 26, bottomTrailing: 26, topTrailing: 26)
}

/// A bento group: its tiles side by side while they fit, stacked when they do not (the narrowest phone, the
/// largest text). The builder is told which of the two it is building, so a tile leans toward a neighbour only
/// when it has one, and may show a shorter form in the row.
public struct ATBento<Content: View>: View {
    private let spacing: CGFloat
    private let content: (_ row: Bool) -> Content
    public init(spacing: CGFloat = 8, @ViewBuilder content: @escaping (_ row: Bool) -> Content) {
        self.spacing = spacing
        self.content = content
    }
    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: spacing) { content(true) }
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: spacing) { content(false) }
        }
    }
}

extension View {
    /// A bento tile: its own surface, filling the space its group gives it, with corners that lean toward its
    /// neighbour. Tiles of one group differ in size and weight; the lead tile carries the colour and the action.
    public func atTile<Art: View>(_ kind: ATSurfaceKind, lean: ATLean = .none, padding: CGFloat = 16,
                                  @ViewBuilder art: @escaping () -> Art) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .atCard(kind, corners: lean.corners, art: art)
    }
    public func atTile(_ kind: ATSurfaceKind, lean: ATLean = .none, padding: CGFloat = 16) -> some View {
        atTile(kind, lean: lean, padding: padding) { EmptyView() }
    }
}

// MARK: - 5 · Fluid Canvas

/// The head of a block that lives on the canvas: its name in the heading face, a quiet detail, an arrow when it
/// opens. At the accessibility text sizes the detail gets its own line, whole.
public struct ATCanvasHead: View {
    private let title: String
    private let detail: String?
    private let chevron: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(title: String, detail: String? = nil, chevron: Bool = false) {
        self.title = title
        self.detail = detail
        self.chevron = chevron
    }
    public var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) { name; mark; Spacer(minLength: 0) }
                    if let detail { Text(detail).font(.footnote.weight(.medium)).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true) }
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    name
                    if let detail { Text(detail).font(.footnote.weight(.medium)).foregroundStyle(VK.ink2).lineLimit(1) }
                    mark
                    Spacer(minLength: 0)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var name: some View { Text(title).font(.vkHeading(.title3, weight: .bold)).foregroundStyle(VK.ink) }
    @ViewBuilder private var mark: some View {
        if chevron { Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(VK.ink2) }
    }
}

/// The decorative ground under a graph that is drawn into the canvas: a wash of pigment and a graphite plate.
/// It is built so that it can never be read as data: it has no outline and no stroke of the data's weight, its
/// strength is capped (`ceiling`), it fades out toward the top and the bottom, and it is hidden from VoiceOver.
/// The data itself stays a solid ink line with its points and its figures in front of it.
public struct ATCanvasTexture: View {
    /// The strongest a canvas texture may be: above this it starts to compete with the data drawn over it.
    public static let ceiling = 0.6
    private let plate: String
    private let pigment: String
    private let tone: ATTone
    private let strength: Double
    @Environment(\.colorScheme) private var scheme

    public init(plate: String, pigment: String, tone: ATTone = .sea, strength: Double = 0.5) {
        self.plate = plate
        self.pigment = pigment
        self.tone = tone
        self.strength = min(max(strength, 0), Self.ceiling)
    }

    public var body: some View {
        ZStack {
            // a thin wash of the block's colour: it places the graph on the map without filling under the line
            ATPigment(pigment, colors: tone.washes, strength: strength * 0.9)
            // the graphite: pencil grey in the light, chalk in the dark — never the data's own ink
            ATInkPlate(plate, style: (scheme == .dark ? AT.chalk : AT.graphite).opacity(strength * (scheme == .dark ? 0.62 : 0.74)), fill: true)
        }
        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.42),
                                     .init(color: .black, location: 0.72), .init(color: .clear, location: 0.97)],
                             startPoint: .top, endPoint: .bottom))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The line that ties a canvas together: a few fine lines wandering down the whole page, behind every block,
/// moving a little slower than the content as the page scrolls. One still drawing, rasterised once; under Reduce
/// Motion it scrolls with the page.
public struct ATThread: View {
    private let height: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public init(height: CGFloat = 2300) { self.height = height }
    public var body: some View {
        Canvas { ctx, size in
            let lines = 5, steps = 420
            for l in 0..<lines {
                var p = Path()
                let u = Double(l) / Double(lines - 1) - 0.5
                for s in 0...steps {
                    let t = Double(s) / Double(steps)
                    // the ribbon swings from the trailing side to the leading side and back, and turns over on the way
                    let mid = 0.5 + 0.36 * sin(t * 12.6 + 0.8) + 0.07 * sin(t * 31.0)
                    let turn = cos(t * 15.0 + 0.4) * 0.9 + 0.25 * sin(t * 6.0)
                    let x = (mid + u * 0.16 * turn) * size.width
                    let pt = CGPoint(x: x, y: t * size.height)
                    s == 0 ? p.move(to: pt) : p.addLine(to: pt)
                }
                let ink = AT.dyn(l % 2 == 0 ? AT.ocean : AT.forest, dark: l % 2 == 0 ? AT.oceanLit : AT.forestLit)
                ctx.stroke(p, with: .color(ink.opacity(l == 2 ? 0.26 : 0.15)), lineWidth: l == 2 ? 0.9 : 0.6)
            }
        }
        .frame(height: height)
        .drawingGroup()
        .visualEffect { [reduceMotion] c, p in
            c.offset(y: reduceMotion ? 0 : -p.frame(in: .scrollView(axis: .vertical)).minY * 0.10)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// A block settling on the canvas as it enters the screen: a few points and a little light, the native scroll
    /// untouched. Settled as soon as a sliver is visible, so a partly visible block never looks disabled. Off under
    /// Reduce Motion and when `active` is false.
    public func atSettle(_ active: Bool = true) -> some View { modifier(ATSettle(active: active)) }
}

private struct ATSettle: ViewModifier {
    let active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        if active, !reduceMotion {
            content.scrollTransition(.animated(.easeOut(duration: 0.35)).threshold(.visible(0.08)), axis: .vertical) { c, phase in
                c.opacity(phase == .bottomTrailing ? 0.6 : 1).offset(y: phase == .bottomTrailing ? 12 : 0)
            }
        } else { content }
    }
}
