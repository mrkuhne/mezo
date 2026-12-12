import SwiftUI
import BoopCore
import BoopDesign

// Living Atlas, the illustrated pass (mezo-r36n9.415, round 2): how the Ma page composes the engraved illustration
// family into its cards. Every block, button and destination is the one the page already had — only the artwork
// inside the surfaces changes, and only in the `.atlaszRajz` look, so the shipped look and the first Atlas pass stay
// as they were for comparison.
//
// Four levels of intensity, on purpose:
//   expressive — Boop's hero card: a full-bleed chalk engraving of a sunrise over ridges, a warm sun, a wash of light
//   rich       — the „A mai napod" slides: the domain's own engraving bleeding off the card, on a wash of its pigment
//   medium     — Heti tanulás, A heted, Rutin, Szakértők: one instrument or object in the top trailing corner
//   quiet      — Szokások (a faint drawing), Idővonal and the bars (none): the data and the buttons come first
//
// Extension point (Frontier roadmap, not built): the subjects are chosen here from what the page already knows (gym
// or sport, the sport's kind, the leading expert). A later scene-state mapper can replace `MaPlate` without touching
// the cards.

/// The artwork inside Boop's hero card: an engraved ridge line rises along the lower edge and thins out behind the
/// message, a warm sun stands in the top trailing corner — beside the sender line, above the headline, so no
/// headline can run under it — over a sweep of sea-glass pigment, with a few fine lines drifting past the sun
/// while the card is on screen.
struct MaBoopRichArt: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    private let sand = AT.rgb(0xEFEADB)

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let big = typeSize.isAccessibilitySize
            // the plate keeps its size and sits on the card's lower edge, however tall the message makes the card
            let iw = w * 1.34, ih = iw * 0.75
            let ox = w - iw * 0.955, oy = h - ih + w * 0.04
            // the sun is ours, not the plate's: always the same spot, whatever the card's height
            let sun = CGPoint(x: w * 0.80, y: w * 0.105), r = w * 0.044
            ZStack {
                ATPigment("sweep", colors: [AT.seaGlass, AT.glacier], strength: 0.30)
                    .frame(width: w * 1.4, height: w * 1.4 * 0.75)
                    .position(x: w * 0.54, y: h - w * 0.28)
                if !big {
                    Circle()
                        .fill(RadialGradient(colors: [sand.opacity(0.50), sand.opacity(0)], center: .center, startRadius: r * 0.7, endRadius: r * 3.6))
                        .frame(width: r * 7.2, height: r * 7.2).position(sun)
                    Circle().fill(sand).frame(width: r * 2, height: r * 2).position(sun)
                }
                ATEngraving("sunrise", deep: true, strength: big ? 0.3 : 1)
                    .frame(width: iw, height: ih)
                    // the plate's own sun and sky stay out: only its land shows
                    .mask(LinearGradient(stops: [.init(color: .clear, location: 0.30), .init(color: .black, location: 0.50)],
                                         startPoint: .top, endPoint: .bottom))
                    .position(x: ox + iw / 2, y: oy + ih / 2)
                    .mask { landMask }
                if !big {
                    ATFlowLines(colors: [AT.seaGlass.opacity(0.0), AT.seaGlass.opacity(0.26), AT.glacier.opacity(0.34)],
                                lines: 9, animated: true, seed: 2.6, lineWidth: 0.7, centre: 0.36, spread: 0.2, fill: 0.02, rise: 0.30)
                        .frame(height: 104)
                        .mask(LinearGradient(stops: [.init(color: .clear, location: 0.50), .init(color: .black, location: 0.96)],
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(maxHeight: .infinity, alignment: .top)
                }
            }
            .frame(width: w, height: h)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Where the land shows: fully along the lower edge and on the trailing side, as a faint trace behind the message.
    private var landMask: some View {
        ZStack {
            LinearGradient(stops: [.init(color: .clear, location: 0.0), .init(color: .clear, location: 0.20),
                                   .init(color: .black.opacity(0.26), location: 0.40), .init(color: .black.opacity(0.40), location: 0.60),
                                   .init(color: .black.opacity(0.92), location: 0.80), .init(color: .black, location: 1.0)],
                           startPoint: .top, endPoint: .bottom)
            LinearGradient(stops: [.init(color: .clear, location: 0.45), .init(color: .black.opacity(0.75), location: 1.0)],
                           startPoint: .leading, endPoint: .trailing)
        }
    }
}

/// The Ma page's plates: which drawing, which pigment, where in the card.
@MainActor
enum MaPlate {
    // — the „A mai napod" slides (300 pt tall, a fixed shape) —

    static var kaja: ATPlateArt {
        ATPlateArt(subject: "bowl", wash: "bloom", washColors: [AT.seaGlass, AT.green],
                   scale: 0.57, centre: UnitPoint(x: 0.746, y: 0.342), washScale: 1.3, washCentre: UnitPoint(x: 0.66, y: 0.34),
                   strength: 1, washStrength: 0.72, fade: .bottomLeading)
    }

    /// Gym day → the dumbbell; a sport → its own object where the library has one; a rest day → the fern.
    static func sport(gym: Bool?, kind: SportKind?) -> ATPlateArt? {
        let pigment = [AT.glacier, AT.blue]
        var gym = gym, kind = kind
        #if DEBUG
        // Simulator review: `-maSportArt volleyball|running|rest|bike` shows the slide's other plates on the same day.
        switch UserDefaults.standard.string(forKey: "maSportArt") {
        case "volleyball": gym = false; kind = .volleyball
        case "running": gym = false; kind = .running
        case "bike": gym = false; kind = .bike
        case "rest": gym = nil; kind = nil
        default: break
        }
        #endif
        switch (gym, kind) {
        case (true?, _):
            return ATPlateArt(subject: "dumbbell", wash: "ring", washColors: pigment,
                              scale: 0.557, centre: UnitPoint(x: 0.742, y: 0.355), washScale: 1.05, washCentre: UnitPoint(x: 0.62, y: 0.36),
                              strength: 1, washStrength: 0.68, fade: .bottomLeading)
        case (_, .volleyball?):
            return ATPlateArt(subject: "volleyball", wash: "ring", washColors: pigment,
                              scale: 0.454, centre: UnitPoint(x: 0.687, y: 0.347), washScale: 1.05, washCentre: UnitPoint(x: 0.62, y: 0.36),
                              strength: 1, washStrength: 0.68, fade: .bottomLeading)
        case (_, .running?), (_, .cross?), (_, .hike?), (_, .trx?), (_, .other?):
            return ATPlateArt(subject: "shoe", wash: "sweep", washColors: pigment,
                              scale: 0.549, centre: UnitPoint(x: 0.727, y: 0.341), washScale: 1.2, washCentre: UnitPoint(x: 0.6, y: 0.36),
                              strength: 1, washStrength: 0.70, fade: .bottomLeading)
        case (nil, nil):
            return ATPlateArt(subject: "fern", wash: "bloom", washColors: [AT.seaGlass, AT.green],
                              scale: 0.40, centre: UnitPoint(x: 0.74, y: 0.31), tall: 0.46, washScale: 1.2, washCentre: UnitPoint(x: 0.66, y: 0.36),
                              strength: 0.9, washStrength: 0.45, fade: .bottomLeading)
        default:
            return nil   // no drawing of this sport yet: the first pass's line icon stays
        }
    }

    /// Egészség: the dial is the picture; the anatomy plate is a quiet figure on the other side of the card.
    static var health: ATPlateArt {
        ATPlateArt(subject: "back", wash: "bands", washColors: [AT.seaGlass, AT.sea],
                   scale: 0.627, centre: UnitPoint(x: 0.208, y: 0.60), washScale: 1.3, washCentre: UnitPoint(x: 0.55, y: 0.34),
                   strength: 0.46, washStrength: 0.50, fade: .bottomTrailing)
    }

    // — the full-width cards (their height follows the text: positions are measured from the top) —

    static var tanulas: ATPlateArt {
        ATPlateArt(subject: "loupe", wash: "bloom", washColors: [AT.seaGlass, AT.sea],
                   scale: 0.376, centre: UnitPoint(x: 0.9155, y: 0.195), tall: 0.36, washScale: 1.0, washCentre: UnitPoint(x: 0.74, y: 0.2),
                   strength: 0.95, washStrength: 0.62, fade: .leading, fromTop: true)
    }

    static var aHeted: ATPlateArt {
        ATPlateArt(subject: "spyglass", wash: "sweep", washColors: [AT.glacier, AT.blue],
                   scale: 0.3825, centre: UnitPoint(x: 0.806, y: 0.193), tall: 0.30, washScale: 1.1, washCentre: UnitPoint(x: 0.66, y: 0.2),
                   strength: 0.95, washStrength: 0.66, fade: .leading, fromTop: true)
    }

    static var rutin: ATPlateArt {
        ATPlateArt(subject: "compass", wash: "ridge", washColors: [AT.seaGlass, AT.green],
                   scale: 0.252, centre: UnitPoint(x: 0.873, y: 0.162), tall: 0.30, washScale: 1.2, washCentre: UnitPoint(x: 0.5, y: -0.05),
                   strength: 0.95, washStrength: 0.42, fade: .leading, fromTop: true)
    }

    /// Szokások is a working surface (rings, a button): only a faint drawing in its corner.
    static var szokasok: ATPlateArt {
        ATPlateArt(subject: "stones", scale: 0.275, centre: UnitPoint(x: 0.8575, y: 0.144), tall: 0.26,
                   strength: 0.55, fade: .leading, fromTop: true)
    }

    /// The leading expert's object, in chalk on the deep card.
    static func szakertok(_ expert: SzExpertKey) -> ATPlateArt {
        var expert = expert
        #if DEBUG
        // Simulator review: `-maExpertArt edzo|szomnologus|…` shows another expert's plate on the same card.
        if let raw = UserDefaults.standard.string(forKey: "maExpertArt"), let e = SzExpertKey(rawValue: raw) { expert = e }
        #endif
        let subject = switch expert {
        case .edzo: "dumbbell"
        case .szomnologus: "moon"
        case .taplalkozo: "bowl"
        case .pszichologus: "fern"
        case .doki: "heart"
        case .drill: "compass"
        case .antropologus: "loupe"
        case .boop: "terrain"
        }
        return ATPlateArt(subject: subject, deep: true, wash: "sweep", washColors: [AT.glacier, AT.seaGlass],
                          scale: expert == .boop ? 0.6 : 0.39, centre: UnitPoint(x: 0.821, y: 0.151), tall: 0.29, washScale: 1.3, washCentre: UnitPoint(x: 0.6, y: 0.5),
                          strength: 0.55, washStrength: 0.20, fade: .leading, fromTop: true)
    }
}

/// The top of the Ma page in the illustrated pass: a contour study and a sweep of pigment behind the date and the
/// dials, thinning out before the first card. It belongs to the ground, so the cards scroll over it.
struct MaPageHeaderArt: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        ATPlateArt(subject: "terrain", wash: "sweep", washColors: [AT.glacier, AT.seaGlass],
                   scale: 1.04, centre: UnitPoint(x: 0.666, y: 0.398), washScale: 1.5, washCentre: UnitPoint(x: 0.62, y: 0.44),
                   strength: scheme == .dark ? 0.30 : 0.26, washStrength: scheme == .dark ? 0.22 : 0.55, fade: .bottom)
            .frame(height: 430)
            .frame(maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea()
    }
}
