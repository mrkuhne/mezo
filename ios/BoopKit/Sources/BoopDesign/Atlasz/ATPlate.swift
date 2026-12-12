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
        let pencil = "eng-" + subject, chalk = pencil + "-chalk"
        let name = dark ? (ATInkStore.has(chalk) ? chalk : pencil) : (ATInkStore.has(pencil) ? pencil : chalk)
        ATInkPlate(name, style: (dark ? AT.chalk : AT.graphite).opacity((dark ? 0.90 : 0.86) * strength))
    }
}

/// A watercolour wash from the library, filled with the palette's pigment.
public struct ATWash: View {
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
    public enum Fade: Sendable { case none, leading, bottomLeading, bottom, trailing }

    var subject: String?
    var deep: Bool
    var wash: String?
    var washColors: [Color]
    /// The drawing's width as a share of the card's width, and where its centre sits in the card.
    var scale: CGFloat
    var centre: UnitPoint
    var washScale: CGFloat
    var washCentre: UnitPoint
    var strength: Double
    var washStrength: Double
    var fade: Fade
    var flip: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(subject: String? = nil, deep: Bool = false, wash: String? = nil, washColors: [Color] = [],
                scale: CGFloat = 0.8, centre: UnitPoint = UnitPoint(x: 0.72, y: 0.4),
                washScale: CGFloat = 1.1, washCentre: UnitPoint = UnitPoint(x: 0.62, y: 0.45),
                strength: Double = 1, washStrength: Double = 0.5, fade: Fade = .leading, flip: Bool = false) {
        self.subject = subject; self.deep = deep; self.wash = wash; self.washColors = washColors
        self.scale = scale; self.centre = centre; self.washScale = washScale; self.washCentre = washCentre
        self.strength = strength; self.washStrength = washStrength; self.fade = fade; self.flip = flip
    }

    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                if let wash {
                    ATWash(wash, colors: washColors, strength: washStrength)
                        .frame(width: w * washScale, height: w * washScale * 0.75)
                        .scaleEffect(x: flip ? -1 : 1)
                        .position(x: w * washCentre.x, y: h * washCentre.y)
                }
                if let subject {
                    // at the largest text sizes the words cover the card: the drawing stays as a faint trace
                    ATEngraving(subject, deep: deep, strength: typeSize.isAccessibilitySize ? strength * 0.28 : strength)
                        .frame(width: w * scale, height: w * scale * 0.75)
                        .scaleEffect(x: flip ? -1 : 1)
                        .position(x: w * centre.x, y: h * centre.y)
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
        case .bottom:
            LinearGradient(stops: [.init(color: .black, location: 0.0), .init(color: .black.opacity(0.6), location: 0.5),
                                   .init(color: .clear, location: 1.0)], startPoint: .top, endPoint: .bottom)
        }
    }
}
#endif
