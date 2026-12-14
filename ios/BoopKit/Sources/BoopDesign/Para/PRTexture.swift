import SwiftUI
import CoreImage
import CoreImage.CIFilterBuiltins
#if canImport(UIKit)
import UIKit
#endif

// The breath of weather on the glass: fine rain traces and a soft crumple, in ONE grey, tileable image.
//
// Built once (off the main thread), cached, and laid over a tile with a soft-light blend (multiply on the near-white porcelain, where soft light has nothing to lift) at a very low opacity
// (`PR.rainGlass`, `PR.rainPorcelain`). Static: nothing animates, nothing is blurred live.

/// Builds the texture bitmap. Pure Core Graphics / Core Image, so it can run on any thread.
public enum PRTextureBuilder {
    /// Pixels per side; shown at `points` per side (so 2x).
    public static let pixels = 1024
    public static let points: CGFloat = 512

    // PRTEXTURE-BUILDER-BEGIN
    nonisolated public static func cgImage() -> CGImage? {
        let n = pixels
        let rect = CGRect(x: 0, y: 0, width: n, height: n)
        let ctx = CIContext(options: [.useSoftwareRenderer: false])

        // (b) the crumple: two scales of blurred noise, tiled before the blur so the edges meet.
        func folds(radius: Double, gain: Double, offset: CGFloat) -> CIImage? {
            guard let noise = CIFilter.randomGenerator().outputImage else { return nil }
            // red channel only, as grey around 0.5
            let m = CIFilter.colorMatrix()
            // the generator's alpha is random too: drop it first, or the colour un-premultiplies into nonsense
            m.inputImage = noise.transformed(by: CGAffineTransform(translationX: offset, y: offset)).cropped(to: rect).settingAlphaOne(in: rect)
            m.rVector = CIVector(x: 1, y: 0, z: 0, w: 0); m.gVector = CIVector(x: 1, y: 0, z: 0, w: 0)
            m.bVector = CIVector(x: 1, y: 0, z: 0, w: 0); m.aVector = CIVector(x: 0, y: 0, z: 0, w: 0)
            m.biasVector = CIVector(x: 0, y: 0, z: 0, w: 1)
            guard let grey = m.outputImage?.cropped(to: rect) else { return nil }
            let tile = CIFilter.affineTile(); tile.inputImage = grey; tile.transform = .identity
            let blur = CIFilter.gaussianBlur(); blur.inputImage = tile.outputImage; blur.radius = Float(radius)
            guard let blurred = blur.outputImage?.cropped(to: rect) else { return nil }
            // stretch the faint spread around 0.5
            let g = CIFilter.colorMatrix()
            g.inputImage = blurred
            // Core Image works in linear light: the noise averages 0.5 there, and the output's neutral grey (sRGB 0.5)
            // is 0.214 — so the spread is centred onto that
            let k = CGFloat(gain), b = 0.214 - 0.5 * k
            g.rVector = CIVector(x: k, y: 0, z: 0, w: 0); g.gVector = CIVector(x: 0, y: k, z: 0, w: 0)
            g.bVector = CIVector(x: 0, y: 0, z: k, w: 0); g.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
            g.biasVector = CIVector(x: b, y: b, z: b, w: 0)
            return g.outputImage?.cropped(to: rect)
        }
        guard let large = folds(radius: 70, gain: 16, offset: 0),
              let medium = folds(radius: 24, gain: 10, offset: 2000) else { return nil }
        // average the two scales (large folds carry more)
        let mix = CIFilter.dissolveTransition()
        mix.inputImage = large; mix.targetImage = medium; mix.time = 0.3
        guard var base = mix.outputImage?.cropped(to: rect) else { return nil }

        // (a) rain traces and droplets, drawn with Core Graphics, wrapped at the edges
        if let streaks = streakImage(n) {
            let over = CIFilter.sourceOverCompositing()
            over.inputImage = CIImage(cgImage: streaks); over.backgroundImage = base
            if let out = over.outputImage?.cropped(to: rect) { base = out }
        }
        return ctx.createCGImage(base, from: rect, format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
    }

    nonisolated private static func streakImage(_ n: Int) -> CGImage? {
        guard let c = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let size = CGFloat(n)
        var seed: UInt64 = 0x9E3779B97F4A7C15
        func rnd() -> CGFloat {   // splitmix64, deterministic
            seed &+= 0x9E3779B97F4A7C15
            var z = seed
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            z ^= z >> 31
            return CGFloat(Double(z >> 11) / Double(1 << 53))
        }
        c.setLineCap(.round)
        // wrap: draw each mark at the 3x3 neighbours so the tile has no seam
        func wrapped(_ draw: (CGFloat, CGFloat) -> Void) {
            for dx in [-size, 0, size] { for dy in [-size, 0, size] { draw(dx, dy) } }
        }
        // streaks: slightly slanted, thin, fading toward the top, a bead at the bottom end
        for _ in 0..<16 {
            let x = rnd() * size, y = rnd() * size
            let len = 140 + rnd() * 300
            let slant = (0.07 + rnd() * 0.11) * (rnd() > 0.3 ? 1 : -0.4)   // mostly one way
            let w = 1.4 + rnd() * 1.6
            let steps = 14
            wrapped { dx, dy in
                for i in 0..<steps {
                    let t0 = CGFloat(i) / CGFloat(steps), t1 = CGFloat(i + 1) / CGFloat(steps)
                    let a = pow(t1, 1.6)            // brighter toward the end where the drop slid
                    let p0 = CGPoint(x: x + dx + slant * len * t0, y: y + dy + len * t0)
                    let p1 = CGPoint(x: x + dx + slant * len * t1, y: y + dy + len * t1)
                    // shadow side, then the light side beside it
                    c.setStrokeColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.42 * a)); c.setLineWidth(w)
                    c.move(to: CGPoint(x: p0.x + w * 0.9, y: p0.y)); c.addLine(to: CGPoint(x: p1.x + w * 0.9, y: p1.y)); c.strokePath()
                    c.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.62 * a)); c.setLineWidth(w * 0.9)
                    c.move(to: p0); c.addLine(to: p1); c.strokePath()
                }
                let end = CGPoint(x: x + dx + slant * len, y: y + dy + len)
                let r = w * 1.9
                c.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.35)); c.fillEllipse(in: CGRect(x: end.x - r + 1.2, y: end.y - r + 1.6, width: r * 2, height: r * 2))
                c.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.7)); c.fillEllipse(in: CGRect(x: end.x - r, y: end.y - r, width: r * 2, height: r * 2))
            }
        }
        // tiny standing droplets
        for _ in 0..<46 {
            let x = rnd() * size, y = rnd() * size, r = 1.6 + rnd() * rnd() * 4.6
            wrapped { dx, dy in
                c.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.32)); c.fillEllipse(in: CGRect(x: x + dx - r + 0.8, y: y + dy - r + 1.2, width: r * 2, height: r * 2))
                c.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.62)); c.fillEllipse(in: CGRect(x: x + dx - r, y: y + dy - r, width: r * 2, height: r * 2))
                c.setFillColor(CGColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 0.55)); c.fillEllipse(in: CGRect(x: x + dx - r * 0.5, y: y + dy - r * 0.5, width: r, height: r))
            }
        }
        return c.makeImage()
    }
    // PRTEXTURE-BUILDER-END
}

#if canImport(UIKit)
/// Holds the built texture: made once, off the main thread, shared by every tile.
public final class PRTextureStore: @unchecked Sendable {
    public static let shared = PRTextureStore()
    private let lock = NSLock()
    private var image: UIImage?

    /// The texture if it is already built.
    public var cached: UIImage? { lock.withLock { image } }

    private func store(_ built: UIImage?) -> UIImage? {
        lock.withLock { if image == nil { image = built }; return image }
    }

    /// Builds it on a utility thread if needed; returns it when ready.
    public func load() async -> UIImage? {
        if let hit = cached { return hit }
        let built = await Task.detached(priority: .utility) { () -> UIImage? in
            guard let cg = PRTextureBuilder.cgImage() else { return nil }
            return UIImage(cgImage: cg, scale: CGFloat(PRTextureBuilder.pixels) / PRTextureBuilder.points, orientation: .up)
        }.value
        return store(built)
    }

    /// Start building early (app launch / first page) so no tile waits.
    public func warm() { Task.detached(priority: .utility) { _ = await PRTextureStore.shared.load() } }
}
#endif

/// The weather layer of a tile: lay it over the paint, inside the tile's own shape. Pinned to the tile, static.
struct PRRainLayer: View {
    let porcelain: Bool
    @Environment(\.prDay) private var day
    @Environment(\.accessibilityReduceTransparency) private var solid
    #if canImport(UIKit)
    @State private var texture: UIImage? = PRTextureStore.shared.cached
    #endif

    var body: some View {
        #if canImport(UIKit)
        Group {
            if !solid, let texture {
                Image(uiImage: texture).resizable(resizingMode: .tile)
                    .blendMode(porcelain ? .multiply : .softLight)
                    .opacity(porcelain ? PR.rainPorcelain : (day ? PR.rainGlass : PR.rainGlassNight))
                    .allowsHitTesting(false)
            } else {
                Color.clear
            }
        }
        .task { if texture == nil && !solid { texture = await PRTextureStore.shared.load() } }
        .accessibilityHidden(true)
        #else
        Color.clear
        #endif
    }
}
