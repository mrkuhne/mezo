#if canImport(UIKit)
import SwiftUI

// The muscle-load map of the Graphite look (mezo-r36n9.419).
//
// The engraved full-body plates (male / female, front / back) are only drawings. What the user's load looks like on
// them is decided HERE, by fixed regions written by hand in each plate's own coordinates — never by the picture
// generator. A region is a group of ellipses (centre x, y and radii, all 0…1 of the plate); the tint is clipped to the
// figure's silhouette (`gr-anat-full-…-mask`, derived from the plate by `atlas7-musclemap.py`) and drawn under the
// engraving. The same script renders the check sheet `kepek-atlas-graphite/izomterkep-ellenorzes.jpg` from THIS file's
// table, so what was checked by eye is what ships. A group with no region on a side is simply not tinted there; the
// readable list with its numbers stays the source of the figures.

/// One ellipse of a region, in the plate's normalised coordinates.
public struct GRMuscleBlob: Sendable, Equatable {
    public let x, y, rx, ry: Double
    public init(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) { self.x = x; self.y = y; self.rx = rx; self.ry = ry }
}

/// One muscle group's load for the map: how used up it is and how much of that came from sport.
public struct GRMuscleLoad: Sendable, Equatable {
    /// chest · shoulder · biceps · triceps · back · core · thigh · glute
    public let group: String
    /// 0…1.
    public let level: Double
    /// 0…1 of the load that came from sport (the rest is the gym).
    public let sportShare: Double
    public init(group: String, level: Double, sportShare: Double) {
        self.group = group; self.level = level; self.sportShare = sportShare
    }
}

public enum GRMusclePlate: String, Sendable, CaseIterable {
    case frontM = "front-m", frontF = "front-f", backM = "back-m", backF = "back-f"

    public static func of(back: Bool, variant: GRBodyVariant) -> GRMusclePlate? {
        switch variant {
        case .male: back ? .backM : .frontM
        case .female: back ? .backF : .frontF
        case .neutral: nil
        }
    }

    /// The plate's drawing in the illustration family.
    public var asset: String {
        switch self {
        case .frontM: "anat-full-front-m"
        case .frontF: "anat-full-front-f"
        case .backM: "anat-full-back-m"
        case .backF: "anat-full-back-f"
        }
    }

    /// The plate's pixel size (all four are exported at the same size).
    public static let pixels = CGSize(width: 518, height: 960)

    /// The part of the plate the figure stands in (x0, y0, x1, y1): what the view shows.
    public var crop: CGRect {
        let c = Self.crops[rawValue] ?? [0, 0, 1, 1]
        return CGRect(x: c[0], y: c[1], width: c[2] - c[0], height: c[3] - c[1])
    }

    public func blobs(_ group: String) -> [GRMuscleBlob] { Self.regions[rawValue]?[group] ?? [] }

    // BEGIN-TABLE (parsed by docs/superpowers/research/boop-arculat/creative-lab/scripts/atlas7-musclemap.py)
    static let crops: [String: [Double]] = [
        "front-m": [0.185, 0.015, 0.815, 0.985],
        "front-f": [0.215, 0.015, 0.775, 0.985],
        "back-m": [0.265, 0.015, 0.890, 0.985],
        "back-f": [0.150, 0.015, 0.730, 0.985],
    ]

    static let regions: [String: [String: [GRMuscleBlob]]] = [
        "front-m": [
            "chest": [b(0.425, 0.265, 0.066, 0.040), b(0.575, 0.265, 0.066, 0.040)],
            "shoulder": [b(0.315, 0.250, 0.040, 0.038), b(0.685, 0.250, 0.040, 0.038)],
            "biceps": [b(0.305, 0.335, 0.034, 0.046), b(0.695, 0.335, 0.034, 0.046)],
            "core": [b(0.500, 0.375, 0.066, 0.072), b(0.405, 0.365, 0.026, 0.052), b(0.595, 0.365, 0.026, 0.052)],
            "thigh": [b(0.410, 0.575, 0.064, 0.086), b(0.588, 0.575, 0.064, 0.086)],
        ],
        "front-f": [
            "chest": [b(0.432, 0.265, 0.058, 0.042), b(0.558, 0.265, 0.058, 0.042)],
            "shoulder": [b(0.330, 0.243, 0.036, 0.034), b(0.660, 0.243, 0.036, 0.034)],
            "biceps": [b(0.320, 0.325, 0.027, 0.044), b(0.670, 0.325, 0.027, 0.044)],
            "core": [b(0.495, 0.375, 0.054, 0.068), b(0.425, 0.365, 0.022, 0.050), b(0.565, 0.365, 0.022, 0.050)],
            "thigh": [b(0.405, 0.570, 0.066, 0.088), b(0.585, 0.570, 0.066, 0.088)],
        ],
        "back-m": [
            "back": [b(0.5775, 0.215, 0.100, 0.046), b(0.480, 0.320, 0.070, 0.056), b(0.675, 0.320, 0.070, 0.056),
                     b(0.495, 0.250, 0.052, 0.030), b(0.660, 0.250, 0.052, 0.030)],
            "shoulder": [b(0.380, 0.235, 0.048, 0.032), b(0.775, 0.235, 0.048, 0.032)],
            "triceps": [b(0.355, 0.310, 0.036, 0.048), b(0.797, 0.310, 0.036, 0.048)],
            "glute": [b(0.495, 0.460, 0.070, 0.052), b(0.655, 0.460, 0.070, 0.052)],
            "thigh": [b(0.490, 0.590, 0.060, 0.072), b(0.665, 0.590, 0.060, 0.072)],
        ],
        "back-f": [
            "back": [b(0.440, 0.215, 0.084, 0.044), b(0.362, 0.315, 0.056, 0.052), b(0.518, 0.315, 0.056, 0.052),
                     b(0.378, 0.247, 0.044, 0.028), b(0.502, 0.247, 0.044, 0.028)],
            "shoulder": [b(0.265, 0.228, 0.038, 0.030), b(0.615, 0.228, 0.038, 0.030)],
            "triceps": [b(0.258, 0.305, 0.029, 0.045), b(0.622, 0.305, 0.029, 0.045)],
            "glute": [b(0.365, 0.460, 0.068, 0.055), b(0.520, 0.460, 0.068, 0.055)],
            "thigh": [b(0.365, 0.590, 0.058, 0.072), b(0.525, 0.590, 0.058, 0.072)],
        ],
    ]
    // END-TABLE

    private static func b(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> GRMuscleBlob { GRMuscleBlob(x, y, rx, ry) }
}

/// One engraved figure with the week's load washed onto its muscles: ocean blue for the gym, green for sport, the
/// stronger the load the deeper the wash. Decorative for VoiceOver — the list under it carries the numbers.
public struct GRMuscleFigure: View {
    private let plate: GRMusclePlate
    private let loads: [GRMuscleLoad]
    @Environment(\.colorScheme) private var scheme

    public init(plate: GRMusclePlate, loads: [GRMuscleLoad]) { self.plate = plate; self.loads = loads }

    public var body: some View {
        let dark = scheme == .dark
        if let art = GRArtStore.image(plate.asset, dark: dark) {
            let mask = GRArtStore.image(plate.asset + "-mask", dark: false)
            let crop = plate.crop
            // the wash's own pair: a little livelier than the legend's ocean and forest, so it reads on the engraving
            let gym = dark ? Color(red: 0.45, green: 0.73, blue: 0.85) : Color(red: 0.13, green: 0.46, blue: 0.66)
            let sport = dark ? Color(red: 0.50, green: 0.82, blue: 0.66) : Color(red: 0.16, green: 0.62, blue: 0.40)
            Canvas { ctx, size in
                // the whole plate's rect, placed so that the crop fills the canvas
                let w = size.width / crop.width, h = size.height / crop.height
                let full = CGRect(x: -crop.minX * w, y: -crop.minY * h, width: w, height: h)
                ctx.drawLayer { layer in
                    if let mask { layer.clipToLayer { $0.draw(Image(uiImage: mask), in: full) } }
                    layer.addFilter(.blur(radius: max(1.5, size.width * 0.014)))
                    for load in loads where load.level > 0.02 {
                        // a light load is a breath of colour, a heavy one a deep wash
                        let tint = gym.mix(with: sport, by: min(max(load.sportShare, 0), 1))
                            .opacity(0.06 + 0.80 * pow(min(max(load.level, 0), 1), 1.3))
                        for b in plate.blobs(load.group) {
                            let r = CGRect(x: full.minX + (b.x - b.rx) * full.width, y: full.minY + (b.y - b.ry) * full.height,
                                           width: 2 * b.rx * full.width, height: 2 * b.ry * full.height)
                            layer.fill(Path(ellipseIn: r), with: .color(tint))
                        }
                    }
                }
                ctx.draw(Image(uiImage: art), in: full)
            }
            .aspectRatio((crop.width * GRMusclePlate.pixels.width) / (crop.height * GRMusclePlate.pixels.height), contentMode: .fit)
            .accessibilityHidden(true)
        }
    }
}
#endif
