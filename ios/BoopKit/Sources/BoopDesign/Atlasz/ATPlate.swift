import SwiftUI
#if canImport(UIKit)
import UIKit
import ImageIO

// Living Atlas, the illustrated pass (mezo-r36n9.415, round 2): the engraved illustration family and the pigment
// washes, composed into card surfaces.
//
// The library stores every drawing as a one-channel ink map (`ink-eng-<subject>.heic` a graphite drawing on paper,
// `ink-eng-<subject>-chalk.heic` its chalk partner on black, `ink-wash-<name>.heic` a watercolour wash). Here a map is
// decoded once, off the main thread, into a template image whose alpha is the ink; after that it is an ordinary
// image filled with a colour or a gradient — no mask and no filter while the page scrolls.
//
// Extension point (Frontier roadmap, not built): a scene-state mapper can choose `subject`, `wash` and the colours
// from validated data; the views take plain parameters and know nothing about where they come from.

extension ATInkStore {
    private static var templates: [String: UIImage] = [:]
    private static var loading: [String: Task<InkBox, Never>] = [:]
    private static var known: [String: URL?] = [:]

    private struct InkBox: @unchecked Sendable { let image: UIImage? }

    static func url(_ name: String) -> URL? {
        if let hit = known[name] { return hit }
        let url = Bundle.module.url(forResource: "ink-" + name, withExtension: "heic")
            ?? Bundle.module.url(forResource: "ink-" + name, withExtension: "heic", subdirectory: "Atlasz")
        known[name] = .some(url)
        return url
    }

    /// Is this drawing in the bundle?
    public static func has(_ name: String) -> Bool { url(name) != nil }

    /// A map that is already decoded (so a view that comes back on screen paints at once).
    public static func cachedTemplate(_ name: String) -> UIImage? { templates[name] }

    /// The ink map as a template image: the ink is its alpha channel. Decoded once, off the main thread.
    public static func template(_ name: String) async -> UIImage? {
        if let hit = templates[name] { return hit }
        if let running = loading[name] { return await running.value.image }
        guard let url = url(name) else { return nil }
        let task = Task.detached(priority: .userInitiated) { InkBox(image: decodeTemplate(url)) }
        loading[name] = task
        let image = await task.value.image
        loading[name] = nil
        if let image { templates[name] = image }
        return image
    }

    /// Brightness → alpha: an 8-bit grey + alpha image (white, premultiplied), two bytes a pixel.
    private nonisolated static func decodeTemplate(_ url: URL) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let w = cg.width, h = cg.height
        var grey = [UInt8](repeating: 0, count: w * h)
        let drawn = grey.withUnsafeMutableBytes { buffer -> Bool in
            guard let ctx = CGContext(data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drawn else { return nil }
        var pixels = [UInt8](repeating: 0, count: w * h * 2)
        pixels.withUnsafeMutableBufferPointer { out in
            grey.withUnsafeBufferPointer { g in
                for i in 0..<(w * h) { let v = g[i]; out[2 * i] = v; out[2 * i + 1] = v }
            }
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 16, bytesPerRow: w * 2,
                                  space: CGColorSpaceCreateDeviceGray(),
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { return nil }
        return UIImage(cgImage: image, scale: 1, orientation: .up)
    }
}

extension ATInkStore {
    /// Where the drawn object sits inside each plate (shares of the image: x0, x1, y0, y1; every plate is 4:3).
    /// A composition places the *object*, so a pencil drawing and its chalk partner land on the same spot at the
    /// same size although the two images frame it differently. Measured from the exported maps (ink-export-kor2.py).
    static let subjects: [String: (x0: CGFloat, x1: CGFloat, y0: CGFloat, y1: CGFloat)] = [
        "eng-back": (0.37, 0.93, 0.08, 0.94), "eng-back-chalk": (0.39, 0.92, 0.01, 0.97),
        "eng-bowl": (0.37, 0.90, 0.29, 0.78), "eng-bowl-chalk": (0.30, 0.93, 0.21, 0.71),
        "eng-compass": (0.45, 0.90, 0.11, 0.82), "eng-compass-chalk": (0.41, 0.88, 0.21, 0.75),
        "eng-dumbbell": (0.42, 1.00, 0.18, 0.88), "eng-dumbbell-chalk": (0.35, 0.96, 0.19, 0.69),
        "eng-fern": (0.45, 0.85, 0.12, 0.90), "eng-fern-chalk": (0.47, 0.86, 0.12, 0.86),
        "eng-heart-chalk": (0.42, 0.85, 0.09, 0.82),
        "eng-loupe": (0.39, 0.96, 0.21, 0.91), "eng-loupe-chalk": (0.28, 0.96, 0.21, 0.83),
        "eng-moon-chalk": (0.39, 0.91, 0.13, 0.84),
        "eng-shoe": (0.35, 0.91, 0.33, 0.72), "eng-shoe-chalk": (0.35, 0.92, 0.26, 0.70),
        "eng-spyglass": (0.40, 0.85, 0.30, 0.71), "eng-spyglass-chalk": (0.33, 0.82, 0.17, 0.85),
        "eng-stones": (0.34, 0.89, 0.19, 0.87), "eng-stones-chalk": (0.30, 0.86, 0.10, 0.88),
        "eng-terrain": (0.09, 0.92, 0.18, 0.77), "eng-terrain-chalk": (0.08, 1.00, 0.15, 0.87),
        "eng-volleyball": (0.50, 0.86, 0.21, 0.71), "eng-volleyball-chalk": (0.44, 0.86, 0.20, 0.76),
    ]

    /// The plate a surface gets for a subject: the graphite drawing on a light surface, its chalk partner on a dark
    /// or a deep one (a pencil drawing turned light-on-dark would read as a photographic negative).
    static func engraving(_ subject: String, dark: Bool) -> String {
        let pencil = "eng-" + subject, chalk = pencil + "-chalk"
        return dark ? (has(chalk) ? chalk : pencil) : (has(pencil) ? pencil : chalk)
    }
}

/// A library ink map filled with any style. Decorative: hidden from VoiceOver.
public struct ATInkPlate<S: ShapeStyle>: View {
    let name: String
    let style: S
    var fill: Bool
    @State private var image: UIImage?
    public init(_ name: String, style: S, fill: Bool = false) {
        self.name = name; self.style = style; self.fill = fill
        _image = State(initialValue: ATInkStore.cachedTemplate(name))
    }
    public var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).renderingMode(.template).resizable().interpolation(.high)
                    .aspectRatio(contentMode: fill ? .fill : .fit)
                    .foregroundStyle(style)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.4), value: image != nil)
        .task(id: name) {
            image = ATInkStore.cachedTemplate(name)
            if image == nil { image = await ATInkStore.template(name) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// An engraved illustration by surface: the graphite drawing on a light surface, its chalk partner on a dark or a
/// deep one (a pencil drawing turned light-on-dark would read as a photographic negative).
public struct ATEngraving: View {
    let subject: String
    var deep: Bool
    var strength: Double
    @Environment(\.colorScheme) private var scheme
    public init(_ subject: String, deep: Bool = false, strength: Double = 1) {
        self.subject = subject; self.deep = deep; self.strength = strength
    }
    public var body: some View {
        let dark = deep || scheme == .dark
        ATInkPlate(ATInkStore.engraving(subject, dark: dark),
                   style: (dark ? AT.chalk : AT.graphite).opacity((deep ? 0.90 : dark ? 0.72 : 0.86) * strength))
    }
}

/// A watercolour wash from the library, filled with the palette's pigment.
public struct ATPigment: View {
    let name: String
    var colors: [Color]
    var strength: Double
    public init(_ name: String, colors: [Color], strength: Double = 0.5) {
        self.name = name; self.colors = colors; self.strength = strength
    }
    public var body: some View {
        ATInkPlate("wash-" + name,
                   style: LinearGradient(colors: colors.map { $0.opacity(strength) }, startPoint: .bottomLeading, endPoint: .topTrailing))
    }
}

/// A plate composed into a card: a pigment wash and an engraved drawing that bleeds off the card's edge, both
/// fading toward the side where the words are. Sizes are shares of the card, so the composition holds on every
/// width. Decorative.
public struct ATPlateArt: View {
    /// Where the words are: the art thins out toward that side.
    public enum Fade: Sendable { case none, leading, bottomLeading, bottom, trailing, bottomTrailing }

    var subject: String?
    var deep: Bool
    var wash: String?
    var washColors: [Color]
    /// The drawn object's width as a share of the card's width, and where the object's centre sits in the card.
    var scale: CGFloat
    var centre: UnitPoint
    /// The object's largest height, as a share of the card's width (a tall partner drawing is shrunk to fit).
    var tall: CGFloat
    var washScale: CGFloat
    var washCentre: UnitPoint
    var strength: Double
    var washStrength: Double
    var fade: Fade
    var flip: Bool
    /// A card whose height follows its text: the vertical positions are shares of the card's width, measured from
    /// the top, so the composition does not move when the text grows.
    var fromTop: Bool
    /// A non-figurative drawing from the library behind the object (contour lines, a route, laps): which map, its
    /// colour, its width as a share of the card's width and where its centre sits.
    var lines: String? = nil
    var linesColor: Color = .clear
    var linesScale: CGFloat = 1.2
    var linesCentre = UnitPoint(x: 0.7, y: 0.4)
    /// Graphite rubbed over the artwork's side of the card (0 = none).
    var grain: Double = 0
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorScheme) private var scheme

    public init(subject: String? = nil, deep: Bool = false, wash: String? = nil, washColors: [Color] = [],
                scale: CGFloat = 0.5, centre: UnitPoint = UnitPoint(x: 0.72, y: 0.4), tall: CGFloat = .infinity,
                washScale: CGFloat = 1.1, washCentre: UnitPoint = UnitPoint(x: 0.62, y: 0.45),
                strength: Double = 1, washStrength: Double = 0.5, fade: Fade = .leading, flip: Bool = false,
                fromTop: Bool = false) {
        self.subject = subject; self.deep = deep; self.wash = wash; self.washColors = washColors
        self.scale = scale; self.centre = centre; self.tall = tall; self.washScale = washScale; self.washCentre = washCentre
        self.strength = strength; self.washStrength = washStrength; self.fade = fade; self.flip = flip
        self.fromTop = fromTop
    }

    /// Adds a non-figurative drawing behind the object (final art direction pass).
    public func lines(_ name: String, color: Color, scale: CGFloat = 1.2, centre: UnitPoint) -> ATPlateArt {
        var copy = self
        copy.lines = name; copy.linesColor = color; copy.linesScale = scale; copy.linesCentre = centre
        return copy
    }
    /// Adds graphite grain over the artwork's side.
    public func grain(_ strength: Double) -> ATPlateArt {
        var copy = self
        copy.grain = strength
        return copy
    }

    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let unit = fromTop ? w : h
            let faint = typeSize.isAccessibilitySize ? 0.28 : 1.0
            ZStack {
                if grain > 0 {
                    ATInkPlate("rub", style: (deep || scheme == .dark ? AT.chalk : AT.graphite).opacity(grain * faint), fill: true)
                        .frame(width: w, height: h).clipped()
                }
                if let lines {
                    ATInkPlate(lines, style: linesColor.opacity(faint))
                        .frame(width: w * linesScale, height: w * linesScale * 0.75)
                        .scaleEffect(x: flip ? -1 : 1)
                        .position(x: w * linesCentre.x, y: unit * linesCentre.y)
                }
                if let wash {
                    // on an ordinary dark card the pigment glows: a little less of it does the same work
                    ATPigment(wash, colors: washColors, strength: washStrength * (scheme == .dark && !deep ? 0.72 : 1) * (typeSize.isAccessibilitySize ? 0.5 : 1))
                        .frame(width: w * washScale, height: w * washScale * 0.75)
                        .scaleEffect(x: flip ? -1 : 1)
                        .position(x: w * washCentre.x, y: unit * washCentre.y)
                }
                if let subject {
                    // at the largest text sizes the words cover the card: the drawing stays as a faint trace
                    let box = ATInkStore.subjects[ATInkStore.engraving(subject, dark: deep || scheme == .dark)] ?? (0, 1, 0, 1)
                    let bw = box.x1 - box.x0, bh = (box.y1 - box.y0) * 0.75          // the object, in image widths
                    let iw = min(w * scale / bw, w * tall / bh), ih = iw * 0.75      // the whole plate
                    ATEngraving(subject, deep: deep, strength: typeSize.isAccessibilitySize ? strength * 0.28 : strength)
                        .frame(width: iw, height: ih)
                        .position(x: w * centre.x + (0.5 - (box.x0 + box.x1) / 2) * iw,
                                  y: unit * centre.y + (0.5 - (box.y0 + box.y1) / 2) * ih)
                }
            }
            .frame(width: w, height: h)
            .mask { mask }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var mask: some View {
        switch fade {
        case .none:
            Rectangle()
        case .leading:
            LinearGradient(stops: [.init(color: .clear, location: 0.0), .init(color: .black.opacity(0.22), location: 0.26),
                                   .init(color: .black, location: 0.62)], startPoint: .leading, endPoint: .trailing)
        case .trailing:
            LinearGradient(stops: [.init(color: .clear, location: 0.0), .init(color: .black.opacity(0.22), location: 0.26),
                                   .init(color: .black, location: 0.62)], startPoint: .trailing, endPoint: .leading)
        case .bottomLeading:
            LinearGradient(stops: [.init(color: .clear, location: 0.0), .init(color: .black.opacity(0.14), location: 0.36),
                                   .init(color: .black, location: 0.64)], startPoint: .bottomLeading, endPoint: .topTrailing)
        case .bottomTrailing:
            LinearGradient(stops: [.init(color: .clear, location: 0.0), .init(color: .black.opacity(0.14), location: 0.38),
                                   .init(color: .black, location: 0.70)], startPoint: .bottomTrailing, endPoint: .topLeading)
        case .bottom:
            LinearGradient(stops: [.init(color: .black, location: 0.0), .init(color: .black.opacity(0.6), location: 0.5),
                                   .init(color: .clear, location: 1.0)], startPoint: .top, endPoint: .bottom)
        }
    }
}
#endif
