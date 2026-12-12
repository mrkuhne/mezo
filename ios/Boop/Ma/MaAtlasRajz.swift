import SwiftUI
import BoopCore
import BoopDesign

// Living Atlas, the illustrated pass (mezo-r36n9.415, round 2): how the Ma page composes the engraved illustration
// family into its cards. Every block, button and destination is the one the page already had — only the artwork
// inside the surfaces changes, and only in the `.atlaszRajz` look, so the shipped look and the first Atlas pass stay
// as they were for comparison.
//
// Three levels of intensity, on purpose (final art direction pass, owner 2026-12-12):
//   hero       — Boop's message (deep petrol) and Szakértők (deep ocean): a deep surface, a chalk engraving across it
//   expressive — the „A mai napod" slides, A heted, Rutin: a card that *is* its pigment (forest, ocean, sea), the
//                domain's engraving large in the pooled colour, with contour lines and graphite grain around it
//   quiet      — Heti tanulás, Szokások (a faint drawing on porcelain), Idővonal and the bars (none): data first
// The page's rhythm, top to bottom: hero · quiet · expressive · expressive · quiet · expressive · hero · quiet.
//
// Extension point (Frontier roadmap, not built): the subjects are chosen here from what the page already knows (gym
// or sport, the sport's kind, the leading expert). A later scene-state mapper can replace `MaPlate` without touching
// the cards.

/// The artwork inside Boop's hero card: an engraved ridge line rises along the lower edge and thins out behind the
/// message, a warm sun stands in the top trailing corner — beside the sender line, above the headline, so no
/// headline can run under it — over a sweep of sea-glass pigment, with a few fine lines drifting past the sun
/// while the card is on screen.
struct MaBoopRichArt: View {
    /// The message's own time („06:40"): an evening message gets the evening plate and a moon, not a sunrise.
    var time: String? = nil
    @Environment(\.dynamicTypeSize) private var typeSize
    private let sand = AT.rgb(0xEFEADB)

    /// Evening or night by the message's time (from 17:00 to 04:00). No time → the morning brief.
    static func isEvening(_ time: String?) -> Bool {
        #if DEBUG
        // Simulator review: `-maBoopArt evening|morning` shows the other scene on the same message.
        if let forced = UserDefaults.standard.string(forKey: "maBoopArt") { return forced == "evening" }
        #endif
        guard let time, let hour = Int(time.prefix(2)) else { return false }
        return hour >= 17 || hour < 4
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let big = typeSize.isAccessibilitySize
            // the plate keeps its size and sits on the card's lower edge, however tall the message makes the card
            let iw = w * 1.34, ih = iw * 0.75
            let ox = w - iw * 0.955, oy = h - ih + w * 0.04
            // the sun is ours, not the plate's: always the same spot, whatever the card's height
            let sun = CGPoint(x: w * 0.80, y: w * 0.105), r = w * 0.044
            let evening = Self.isEvening(time)
            let light = evening ? AT.rgb(0xDCE9F0) : sand
            ZStack {
                // two pigments under the land: the card is petrol, its valley runs toward ocean
                ATPigment("sweep", colors: [AT.rgb(0x3D93B8), AT.seaGlass], strength: evening ? 0.26 : 0.36)
                    .frame(width: w * 1.4, height: w * 1.4 * 0.75)
                    .position(x: w * 0.54, y: h - w * 0.28)
                if !big {
                    Circle()
                        .fill(RadialGradient(colors: [light.opacity(evening ? 0.30 : 0.50), light.opacity(0)], center: .center, startRadius: r * 0.7, endRadius: r * 3.6))
                        .frame(width: r * 7.2, height: r * 7.2).position(sun)
                    if evening {
                        // a waxing crescent: the disc with a bite out of its leading side
                        Circle().fill(light).frame(width: r * 2, height: r * 2)
                            .mask {
                                Rectangle().overlay(Circle().frame(width: r * 1.9, height: r * 1.9).offset(x: -r * 0.62, y: -r * 0.16).blendMode(.destinationOut))
                                    .compositingGroup()
                            }
                            .position(sun)
                    } else {
                        Circle().fill(sand).frame(width: r * 2, height: r * 2).position(sun)
                    }
                }
                ATEngraving(evening ? "evening" : "sunrise", deep: true, strength: big ? 0.3 : 1)
                    .frame(width: iw, height: ih)
                    // the plate's own sun (or moon) and sky stay out: only its land shows
                    .mask(LinearGradient(stops: [.init(color: .clear, location: evening ? 0.31 : 0.30), .init(color: .black, location: evening ? 0.42 : 0.50)],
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

/// The Ma page's plates: which drawing, which pigment, where in the card. An expressive card's plate sits on its
/// tone's pigment surface (`MaTone`): the wash, the contour lines and the drawing all come from that one tone.
@MainActor
enum MaPlate {
    // — the „A mai napod" slides (300 pt tall, a fixed shape): expressive —

    static var kaja: ATPlateArt {
        ATPlateArt(subject: "bowl", wash: "bloom", washColors: ATTone.forest.washes,
                   scale: 0.63, centre: UnitPoint(x: 0.775, y: 0.352), washScale: 1.3, washCentre: UnitPoint(x: 0.70, y: 0.32),
                   strength: 1, washStrength: 0.62, fade: .bottomLeading)
            .lines("contour", color: ATTone.forest.lineInk, scale: 1.55, centre: UnitPoint(x: 0.76, y: 0.37))
            .grain(0.55)
    }

    /// Gym day → the dumbbell. A sport → its own object where the library has one (volleyball; a shoe for running
    /// and hiking); every other sport gets a non-figurative plate that fits how it moves — never another sport's
    /// object. A rest day → the fern.
    static func sport(gym: Bool?, kind: SportKind?) -> ATPlateArt? {
        let tone = ATTone.ocean
        var gym = gym, kind = kind
        #if DEBUG
        // Simulator review: `-maSportArt <sport>|rest` shows the slide's other plates on the same day.
        if let raw = UserDefaults.standard.string(forKey: "maSportArt") {
            if raw == "rest" { gym = nil; kind = nil } else if let k = SportKind(rawValue: raw) { gym = false; kind = k }
        }
        #endif
        func object(_ subject: String, scale: CGFloat, centre: UnitPoint, wash: String, lines: String,
                    linesScale: CGFloat = 1.55, linesCentre: UnitPoint = UnitPoint(x: 0.76, y: 0.38)) -> ATPlateArt {
            ATPlateArt(subject: subject, wash: wash, washColors: tone.washes,
                       scale: scale, centre: centre, washScale: 1.15, washCentre: UnitPoint(x: 0.66, y: 0.34),
                       strength: 1, washStrength: 0.62, fade: .bottomLeading)
                .lines(lines, color: tone.lineInk, scale: linesScale, centre: linesCentre)
                .grain(0.55)
        }
        /// No object: the movement itself, drawn large in the tone's ink over its wash.
        func motion(_ lines: String, scale: CGFloat = 1.0, centre: UnitPoint = UnitPoint(x: 0.66, y: 0.36), wash: String = "sweep") -> ATPlateArt {
            ATPlateArt(wash: wash, washColors: tone.washes, washScale: 1.2, washCentre: UnitPoint(x: 0.64, y: 0.34),
                       washStrength: 0.66, fade: .bottomLeading)
                .lines(lines, color: AT.dyn(tone.edge.opacity(0.92), dark: tone.glow.opacity(0.85)), scale: scale, centre: centre)
                .grain(0.55)
        }
        switch (gym, kind) {
        case (true?, _):
            return object("dumbbell", scale: 0.60, centre: UnitPoint(x: 0.765, y: 0.36), wash: "ring", lines: "contour")
        case (_, .volleyball?):
            return object("volleyball", scale: 0.47, centre: UnitPoint(x: 0.70, y: 0.35), wash: "ring", lines: "force-arc",
                          linesScale: 1.25, linesCentre: UnitPoint(x: 0.60, y: 0.36))
        case (_, .running?):
            return object("shoe", scale: 0.58, centre: UnitPoint(x: 0.74, y: 0.345), wash: "sweep", lines: "sport-route",
                          linesScale: 1.3, linesCentre: UnitPoint(x: 0.56, y: 0.50))
        case (_, .hike?):
            return object("shoe", scale: 0.58, centre: UnitPoint(x: 0.74, y: 0.345), wash: "ridge", lines: "sport-ridge",
                          linesScale: 1.3, linesCentre: UnitPoint(x: 0.56, y: 0.30))
        case (_, .bike?): return motion("sport-wind")
        case (_, .swim?): return motion("sleep-strata", scale: 0.95, centre: UnitPoint(x: 0.68, y: 0.38), wash: "bands")
        case (_, .football?), (_, .basketball?), (_, .tennis?): return motion("force-arc", scale: 1.05, centre: UnitPoint(x: 0.64, y: 0.36), wash: "ring")
        case (_, .cross?), (_, .trx?): return motion("sport-laps", scale: 0.92, centre: UnitPoint(x: 0.70, y: 0.36), wash: "ring")
        case (_, .other?): return motion("sport-route", scale: 1.15, centre: UnitPoint(x: 0.60, y: 0.40))
        case (nil, nil), (false?, nil):
            return ATPlateArt(subject: "fern", wash: "bloom", washColors: ATTone.forest.washes,
                              scale: 0.42, centre: UnitPoint(x: 0.75, y: 0.32), tall: 0.48, washScale: 1.2, washCentre: UnitPoint(x: 0.68, y: 0.34),
                              strength: 0.95, washStrength: 0.55, fade: .bottomLeading)
                .lines("contour", color: ATTone.forest.lineInk, scale: 1.45, centre: UnitPoint(x: 0.76, y: 0.36))
                .grain(0.5)
        }
    }

    /// The Sport slide's tone: ocean for a session, forest for a rest day (the fern's own colour).
    static func sportTone(gym: Bool?, kind: SportKind?) -> ATTone {
        #if DEBUG
        if let raw = UserDefaults.standard.string(forKey: "maSportArt") { return raw == "rest" ? .forest : .ocean }
        #endif
        return gym == true || kind != nil ? .ocean : .forest
    }

    /// Egészség: the dial is the picture, standing in the pooled pigment with contour rings around it; the anatomy
    /// plate is a quiet figure on the other side of the card.
    static var health: ATPlateArt {
        ATPlateArt(subject: "back", wash: "bands", washColors: ATTone.sea.washes,
                   scale: 0.627, centre: UnitPoint(x: 0.208, y: 0.60), washScale: 1.3, washCentre: UnitPoint(x: 0.60, y: 0.30),
                   strength: 0.50, washStrength: 0.50, fade: .bottomTrailing)
            .lines("contour-core", color: ATTone.sea.lineInk, scale: 1.15, centre: UnitPoint(x: 0.70, y: 0.42))
            .grain(0.5)
    }

    // — the layout exploration's modules —

    /// The dial module: a faint ridge of the terrain study in its trailing corner, under the third dial.
    static var dialsModule: ATPlateArt {
        ATPlateArt(subject: "terrain", wash: "ridge", washColors: ATTone.sea.washes,
                   scale: 0.62, centre: UnitPoint(x: 0.84, y: 0.78), washScale: 0.9, washCentre: UnitPoint(x: 0.84, y: 0.9),
                   strength: 0.34, washStrength: 0.30, fade: .leading)
    }

    // — the full-width cards (their height follows the text: positions are measured from the top) —

    /// Heti tanulás is a quiet card (figures, a week of dots, a question): a faint drawing on porcelain, no pigment.
    static var tanulas: ATPlateArt {
        ATPlateArt(subject: "loupe", scale: 0.376, centre: UnitPoint(x: 0.9155, y: 0.195), tall: 0.36,
                   strength: 0.62, fade: .leading, fromTop: true)
            .lines("contour", color: AT.contour, scale: 1.0, centre: UnitPoint(x: 0.90, y: 0.20))
    }

    /// A heted: expressive, ocean.
    static var aHeted: ATPlateArt {
        ATPlateArt(subject: "spyglass", wash: "sweep", washColors: ATTone.ocean.washes,
                   scale: 0.39, centre: UnitPoint(x: 0.812, y: 0.186), tall: 0.30, washScale: 1.1, washCentre: UnitPoint(x: 0.70, y: 0.18),
                   strength: 1, washStrength: 0.60, fade: .leading, fromTop: true)
            .lines("contour", color: ATTone.ocean.lineInk, scale: 1.25, centre: UnitPoint(x: 0.80, y: 0.22))
            .grain(0.5)
    }

    /// A heted on the open canvas: the drawing and its contour lines only — the pool under it is painted by the block.
    static var aHetedOpen: ATPlateArt {
        ATPlateArt(subject: "spyglass", scale: 0.37, centre: UnitPoint(x: 0.815, y: 0.20), tall: 0.30,
                   strength: 1, fade: .leading, fromTop: true)
            .lines("contour", color: ATTone.ocean.lineInk, scale: 1.1, centre: UnitPoint(x: 0.82, y: 0.22))
    }

    /// Rutin: expressive, sea — the compass over the rings of a destination.
    static var rutin: ATPlateArt {
        ATPlateArt(subject: "compass", wash: "ridge", washColors: ATTone.sea.washes,
                   scale: 0.258, centre: UnitPoint(x: 0.870, y: 0.156), tall: 0.30, washScale: 1.2, washCentre: UnitPoint(x: 0.62, y: -0.02),
                   strength: 1, washStrength: 0.50, fade: .leading, fromTop: true)
            .lines("contour-core", color: ATTone.sea.lineInk, scale: 0.92, centre: UnitPoint(x: 0.82, y: 0.17))
            .grain(0.5)
    }

    /// Szokások is a working surface (rings, a button): quiet — only a faint drawing in its corner.
    static var szokasok: ATPlateArt {
        ATPlateArt(subject: "stones", scale: 0.275, centre: UnitPoint(x: 0.8575, y: 0.144), tall: 0.26,
                   strength: 0.50, fade: .leading, fromTop: true)
    }

    /// The leading expert's own object, in chalk on the deep card: weights for the trainer, the moon for sleep, a
    /// bowl for nutrition, balanced stones for the mind, the heart for the doctor, a compass for the drill, a loupe
    /// for the anthropologist, the terrain for Boop.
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
        case .pszichologus: "stones"
        case .doki: "heart"
        case .drill: "compass"
        case .antropologus: "loupe"
        case .boop: "terrain"
        }
        return ATPlateArt(subject: subject, deep: true, wash: "sweep", washColors: [AT.rgb(0x57A8D4), AT.seaGlass],
                          scale: expert == .boop ? 0.66 : 0.44, centre: UnitPoint(x: 0.815, y: 0.165), tall: 0.33, washScale: 1.3, washCentre: UnitPoint(x: 0.6, y: 0.5),
                          strength: 0.78, washStrength: 0.26, fade: .leading, fromTop: true)
            .lines("contour", color: AT.chalk.opacity(0.20), scale: 1.25, centre: UnitPoint(x: 0.80, y: 0.22))
    }
}

/// The expressive cards' tones on the Ma page.
enum MaTone {
    static let kaja = ATSurfaceKind.pigment(.forest, .corner)
    static let health = ATSurfaceKind.pigment(.sea, .corner)
    static let aHeted = ATSurfaceKind.pigment(.ocean, .crest)
    static let rutin = ATSurfaceKind.pigment(.sea, .crest)
    @MainActor static func sport(gym: Bool?, kind: SportKind?) -> ATSurfaceKind { .pigment(MaPlate.sportTone(gym: gym, kind: kind), .corner) }
}

/// The top of the Ma page in the illustrated pass: a contour study and a sweep of pigment behind the date and the
/// dials, thinning out before the first card. It belongs to the ground, so the cards scroll over it.
struct MaPageHeaderArt: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        ATPlateArt(subject: "terrain", wash: "sweep", washColors: [AT.dyn(AT.rgb(0x9CC6DC), dark: AT.oceanLit.opacity(0.7)), AT.dyn(AT.rgb(0x8FCDB9), dark: AT.tealLit.opacity(0.6))],
                   scale: 1.04, centre: UnitPoint(x: 0.666, y: 0.398), washScale: 1.5, washCentre: UnitPoint(x: 0.62, y: 0.44),
                   strength: scheme == .dark ? 0.34 : 0.30, washStrength: scheme == .dark ? 0.20 : 0.50, fade: .bottom)
            .frame(height: 430)
            .frame(maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea()
    }
}
