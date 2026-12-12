import SwiftUI
import BoopDesign

// Living Atlas, the layout exploration (mezo-r36n9.415, round 4): is a vertical stack of similar cards the best
// composition for Ma? Three reversible variants over the same page — the same blocks in the same order, the same
// data, actions, destinations, states and accessibility. Only the *form* of a block changes:
//   card   — the illustrated look as approved (the control)
//   open   — the block lives on the page's canvas, no container
//   module — a tile of its own size and weight
// The variants only exist in the illustrated look; every other look is the control.

/// How a block of the Ma page is presented.
enum MaForm: Equatable { case card, open, module }

/// The blocks whose form a layout decides.
enum MaBlock: CaseIterable { case dials, boop, tanulas, napCarousel, szokasok, rutin, szakertok, timeline }

/// The Ma page's composition.
enum MaLayout: String, CaseIterable, Identifiable {
    /// The approved illustrated Ma: the control.
    case kartyak
    /// A — one continuous canvas: borderless blocks, two deep bands that dissolve into the page, one line of time.
    case fluid
    /// B — modules of different size and weight, leaning toward each other.
    case bento
    /// C — the canvas where data reads better bare, tiles where grouping helps, cards where a surface earns its place.
    case hibrid

    static let storageKey = "boop.maLayout"
    var id: String { rawValue }
    var label: String {
        switch self {
        case .kartyak: "Kártyák (a mostani)"
        case .fluid: "A · Fluid"
        case .bento: "B · Organikus bento"
        case .hibrid: "C · Hibrid"
        }
    }
    var short: String {
        switch self { case .kartyak: ""; case .fluid: "·A"; case .bento: "·B"; case .hibrid: "·C" }
    }

    /// A stored or typed value → the layout (`-maLayout cards|fluid|bento|hybrid`).
    static func parse(_ s: String) -> MaLayout? {
        switch s.lowercased() {
        case "kartyak", "cards", "control", "kontroll", "0": .kartyak
        case "fluid", "a", "1": .fluid
        case "bento", "b", "2": .bento
        case "hibrid", "hybrid", "c", "3": .hibrid
        default: nil
        }
    }

    /// The stored choice. Written by the Ma page, on the main thread.
    nonisolated(unsafe) static var stored: MaLayout = parse(UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .kartyak

    /// The layout the page paints: the stored one in the illustrated look, the control everywhere else.
    static var current: MaLayout { VKLook.current.rich ? stored : .kartyak }

    /// The form of a block in this layout. Pure: the whole exploration is this table.
    func form(_ block: MaBlock) -> MaForm {
        switch (self, block) {
        case (.kartyak, _), (_, .napCarousel): .card
        case (.fluid, _): .open
        case (.bento, .szakertok): .card
        case (.bento, _): .module
        case (.hibrid, .dials), (.hibrid, .rutin), (.hibrid, .timeline): .open
        case (.hibrid, .tanulas), (.hibrid, .szokasok): .module
        case (.hibrid, .boop), (.hibrid, .szakertok): .card
        }
    }

    /// The current layout's form of a block.
    static func form(_ block: MaBlock) -> MaForm { current.form(block) }
    /// A composition other than the control is on: the canvas carries the connecting line.
    static var explores: Bool { current != .kartyak }
}

// MARK: - Shared pieces of the open and module forms

/// The head of a block that lives on the canvas: its name in the heading face, a quiet detail, an arrow when it opens.
struct MaOpenHead: View {
    let title: String
    var detail: String? = nil
    var chevron = false
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                // at the largest sizes the detail gets its own line, whole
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

/// A deep band across the page: no card, no corners — a pool of the hero colour with soft, uneven shores that
/// dissolves into the canvas above and below. The content reads in chalk, like on a deep card.
struct MaBand<Art: View, Content: View>: View {
    let top: Color
    let bottom: Color
    /// The soft pigment that trails out of the band into the page.
    var trail: [Color] = [AT.seaGlass, AT.glacier]
    var seed: Double = 0
    @ViewBuilder let art: () -> Art
    @ViewBuilder let content: () -> Content
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        content()
            .environment(\.colorScheme, .dark)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack {
                    // the trail: the band's colour thinning out into the page below it
                    ATPigment("sweep", colors: trail, strength: scheme == .dark ? 0.22 : 0.46)
                        .padding(.horizontal, -30).padding(.top, 60).padding(.bottom, -64)
                    ZStack {
                        LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
                        RadialGradient(colors: [AT.rgb(0x2C7DA8).opacity(0.30), .clear], center: .bottomLeading, startRadius: 0, endRadius: 380)
                        art()
                    }
                    .mask { MaShore(seed: seed).fill(.black).blur(radius: 7).padding(.vertical, 5) }
                    .shadow(color: bottom.opacity(scheme == .dark ? 0.45 : 0.20), radius: 16, x: 0, y: 8)
                }
            }
    }
}

/// The band's outline: straight sides (it runs off the screen), a slow wave along the top and the bottom.
struct MaShore: Shape {
    var seed: Double = 0
    func path(in r: CGRect) -> Path {
        var p = Path()
        let n = 36, amp: CGFloat = 13
        func top(_ t: Double) -> CGFloat { amp * CGFloat(sin(t * 5.1 + seed) * 0.6 + sin(t * 11.3 + seed * 1.7) * 0.4) + amp + 2 }
        func bot(_ t: Double) -> CGFloat { amp * CGFloat(sin(t * 4.3 + seed + 1.9) * 0.65 + sin(t * 9.1 - seed) * 0.35) + amp + 2 }
        p.move(to: CGPoint(x: r.minX - 20, y: r.minY + top(0)))
        for i in 0...n { let t = Double(i) / Double(n); p.addLine(to: CGPoint(x: r.minX + r.width * CGFloat(t), y: r.minY + top(t))) }
        p.addLine(to: CGPoint(x: r.maxX + 20, y: r.minY + top(1)))
        p.addLine(to: CGPoint(x: r.maxX + 20, y: r.maxY - bot(1)))
        for i in stride(from: n, through: 0, by: -1) { let t = Double(i) / Double(n); p.addLine(to: CGPoint(x: r.minX + r.width * CGFloat(t), y: r.maxY - bot(t))) }
        p.addLine(to: CGPoint(x: r.minX - 20, y: r.maxY - bot(0)))
        p.closeSubpath()
        return p
    }
}

/// The line that ties the canvas together: a few fine lines wandering down the whole page, behind every block, moving
/// a little slower than the content as the page scrolls. One still drawing; under Reduce Motion it scrolls with the page.
struct MaThread: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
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
        .frame(height: 2300)
        .drawingGroup()
        .visualEffect { [reduceMotion] c, p in
            c.offset(y: reduceMotion ? 0 : -p.frame(in: .scrollView(axis: .vertical)).minY * 0.10)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// A block arriving on the canvas: it settles as it enters the screen (a few points and a little light), with the
    /// native scroll untouched. Only in the explored layouts, never under Reduce Motion.
    func maArrive() -> some View { modifier(MaArrive()) }

    /// A tile of the modular layouts: its own surface, and corners that lean toward its neighbour.
    func maTile<Art: View>(_ kind: ATSurfaceKind, lean: MaLean = .none, padding: CGFloat = 16, @ViewBuilder art: @escaping () -> Art) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .atCard(kind, corners: lean.corners, art: art)
    }
    func maTile(_ kind: ATSurfaceKind, lean: MaLean = .none, padding: CGFloat = 16) -> some View {
        maTile(kind, lean: lean, padding: padding) { EmptyView() }
    }
}

/// Which way a tile leans: the corners that face its neighbour are tight, the outer ones generous.
enum MaLean {
    case none, leading, trailing, top, bottom
    var corners: RectangleCornerRadii {
        let big: CGFloat = 30, small: CGFloat = 12, mid: CGFloat = 24
        return switch self {
        case .none: RectangleCornerRadii(topLeading: mid, bottomLeading: mid, bottomTrailing: mid, topTrailing: mid)
        case .leading: RectangleCornerRadii(topLeading: big, bottomLeading: big, bottomTrailing: small, topTrailing: small)
        case .trailing: RectangleCornerRadii(topLeading: small, bottomLeading: small, bottomTrailing: big, topTrailing: big)
        case .top: RectangleCornerRadii(topLeading: big, bottomLeading: small, bottomTrailing: small, topTrailing: big)
        case .bottom: RectangleCornerRadii(topLeading: small, bottomLeading: big, bottomTrailing: big, topTrailing: small)
        }
    }
}

private struct MaArrive: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        if MaLayout.explores, !reduceMotion {
            // settled as soon as a sliver of the block is on screen: a block that is only partly visible never looks disabled
            content.scrollTransition(.animated(.easeOut(duration: 0.35)).threshold(.visible(0.08)), axis: .vertical) { c, phase in
                c.opacity(phase == .bottomTrailing ? 0.6 : 1).offset(y: phase == .bottomTrailing ? 12 : 0)
            }
        } else { content }
    }
}
