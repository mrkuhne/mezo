import SwiftUI
import BoopDesign

// Living Atlas, the layout exploration (mezo-r36n9.415, round 4): is a vertical stack of similar cards the best
// composition for Ma? Three reversible variants over the same page — the same blocks in the same order, the same
// data, actions, destinations, states and accessibility. Only the *form* of a block changes:
//   card   — the illustrated look as approved (the control)
//   open   — the block lives on the page's canvas, no container
//   module — a tile of its own size and weight
// The variants only exist in the illustrated look; every other look is the control.
//
// Round 5 (owner decision 2026-12-13): the exploration is closed. The final composition is C · Hibrid with the
// symmetric row of instruments and B's Boop surface, built from the five primitives of the shared kit
// (`ATPrimitive`, BoopDesign/Atlasz/ATComposition.swift). The four earlier compositions stay for comparison.

/// How a block of the Ma page is presented.
enum MaForm: Equatable { case card, open, module }

/// The blocks whose form a layout decides.
enum MaBlock: CaseIterable { case dials, boop, tanulas, napCarousel, szokasok, rutin, szakertok, timeline }

/// The Ma page's composition.
enum MaLayout: String, CaseIterable, Identifiable {
    /// The final composition: instruments on the ground, narrative surfaces, the illustrated carousel, an organic
    /// bento for the habits, the routine and the day's line drawn into the canvas.
    case vegleges
    /// The illustrated Ma as a stack of cards: the control of the exploration.
    case kartyak
    /// A — one continuous canvas: borderless blocks, two deep bands that dissolve into the page, one line of time.
    case fluid
    /// B — modules of different size and weight, leaning toward each other.
    case bento
    /// C — the canvas where data reads better bare, tiles where grouping helps, cards where a surface earns its place.
    case hibrid

    static let storageKey = "boop.maLayout"
    /// What the illustrated look shows when nothing was picked.
    static let standard = MaLayout.vegleges
    var id: String { rawValue }
    var label: String {
        switch self {
        case .vegleges: "Végleges"
        case .kartyak: "Korábbi · Kártyák"
        case .fluid: "Korábbi · A Fluid"
        case .bento: "Korábbi · B Organikus bento"
        case .hibrid: "Korábbi · C Hibrid"
        }
    }
    var short: String {
        switch self { case .vegleges: ""; case .kartyak: "·K"; case .fluid: "·A"; case .bento: "·B"; case .hibrid: "·C" }
    }

    /// A stored or typed value → the layout (`-maLayout final|cards|fluid|bento|hybrid`).
    static func parse(_ s: String) -> MaLayout? {
        switch s.lowercased() {
        case "vegleges", "final", "f": .vegleges
        case "kartyak", "cards", "control", "kontroll", "0": .kartyak
        case "fluid", "a", "1": .fluid
        case "bento", "b", "2": .bento
        case "hibrid", "hybrid", "c", "3": .hibrid
        default: nil
        }
    }

    /// The stored choice. Written by the Ma page, on the main thread.
    nonisolated(unsafe) static var stored: MaLayout = parse(UserDefaults.standard.string(forKey: storageKey) ?? "") ?? standard

    /// The layout the page paints: the stored one in the illustrated look, the control everywhere else.
    static var current: MaLayout { VKLook.current.grafit ? .vegleges : VKLook.current.rich ? stored : .kartyak }

    /// The form of a block in this layout. Pure: the whole exploration is this table.
    func form(_ block: MaBlock) -> MaForm {
        switch (self, block) {
        case (.kartyak, _), (_, .napCarousel): .card
        // the final composition: the symmetric instruments, B's Boop surface, the rest as in C
        case (.vegleges, .dials), (.vegleges, .szakertok): .card
        case (.vegleges, .boop), (.vegleges, .tanulas), (.vegleges, .szokasok): .module
        case (.vegleges, .rutin), (.vegleges, .timeline): .open
        case (.fluid, _): .open
        case (.bento, .szakertok): .card
        case (.bento, _): .module
        case (.hibrid, .dials), (.hibrid, .rutin), (.hibrid, .timeline): .open
        case (.hibrid, .tanulas), (.hibrid, .szokasok): .module
        case (.hibrid, .boop), (.hibrid, .szakertok): .card
        }
    }

    /// The current layout's form of a block.
    static func form(_ block: MaBlock) -> MaForm {
        // Graphite: the weekly learning sits open on the canvas too (no tile)
        if VKLook.current.grafit, block == .tanulas { return .open }
        return current.form(block)
    }
    /// A composition other than the control is on: the canvas carries the connecting line.
    static var explores: Bool { current != .kartyak }
    /// The final composition is on: its refinements (the rule in Boop's surface, the routine's graphite ground) apply.
    static var isFinal: Bool { current == .vegleges }
}

extension MaBlock {
    /// The primitive the block is built from in the final composition.
    var primitive: ATPrimitive {
        switch self {
        case .dials: .instrument
        case .boop, .tanulas, .szakertok: .narrative
        case .napCarousel: .card
        case .szokasok: .bento
        case .rutin, .timeline: .canvas
        }
    }
}

// MARK: - Pieces of the earlier variants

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

extension View {
    /// A block settling on the canvas as it enters the screen, in every composition but the control.
    func maArrive() -> some View { atSettle(MaLayout.explores) }
}
