import SwiftUI
#if canImport(UIKit)
import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins
#endif

// The backdrop and its frosted copy.
//
// The photograph is still; the glass moves over it. So nothing is blurred live: every tile draws a pre-blurred
// copy of the same photograph, pinned to the screen's own coordinates, and reads as frosted glass at no cost
// while scrolling (one texture, no backdrop filters).

/// A backdrop's two faces: as it is, and as seen through frost.
public struct PRBackdropImages: @unchecked Sendable {
    #if canImport(UIKit)
    public let sharp: UIImage
    public let frost: UIImage
    #endif
}

/// Loads each backdrop once and keeps its frosted copy (a 240-point-wide blur, about 0.1 MB).
@MainActor public final class PRBackdropStore {
    public static let shared = PRBackdropStore()
    private var cache: [String: PRBackdropImages] = [:]
    private var missing: Set<String> = []

    public func images(_ tone: PRTone, day: Bool) -> PRBackdropImages? {
        #if canImport(UIKit)
        let name = tone.asset(day: day)
        if let hit = cache[name] { return hit }
        if missing.contains(name) { return nil }
        guard let pair = Self.build(name) else { missing.insert(name); return nil }
        cache[name] = pair
        return pair
        #else
        return nil
        #endif
    }

    /// Builds a mood's five backdrops off the main thread, so changing places never waits on a decode and a blur.
    /// A backdrop asked for before its turn is built on the spot, as before.
    public func warm(day: Bool) {
        #if canImport(UIKit)
        let names = PRTone.allCases.map { $0.asset(day: day) }.filter { cache[$0] == nil && !missing.contains($0) }
        guard !names.isEmpty else { return }
        Task.detached(priority: .utility) {
            var built: [String: PRBackdropImages] = [:]
            for name in names { if let pair = Self.build(name) { built[name] = pair } }
            await MainActor.run {
                for (name, pair) in built where PRBackdropStore.shared.cache[name] == nil { PRBackdropStore.shared.cache[name] = pair }
            }
        }
        #endif
    }

    #if canImport(UIKit)
    nonisolated private static func build(_ name: String) -> PRBackdropImages? {
        guard let sharp = UIImage(named: name, in: .main, with: nil), let frost = frosted(sharp) else { return nil }
        return PRBackdropImages(sharp: sharp, frost: frost)
    }
    // one shared context (thread-safe) instead of one per image
    nonisolated private static let context = CIContext(options: [.useSoftwareRenderer: false])
    nonisolated private static func frosted(_ image: UIImage) -> UIImage? {
        guard let cg = image.cgImage else { return nil }
        let source = CIImage(cgImage: cg)
        let scale = 240 / source.extent.width
        let small = source.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let blur = CIFilter.gaussianBlur()
        blur.inputImage = small.clampedToExtent()
        blur.radius = 9
        guard let out = blur.outputImage?.cropped(to: small.extent),
              let result = context.createCGImage(out, from: small.extent) else { return nil }
        return UIImage(cgImage: result)
    }
    #endif
}

/// The full-screen ground of a Pára page: sky gradient, the photograph over it, a reading veil on top.
public struct PRBackdrop: View {
    let tone: PRTone
    @Environment(\.prDay) private var day
    @Environment(\.accessibilityReduceTransparency) private var solid
    public init(_ tone: PRTone) { self.tone = tone }

    public var body: some View {
        ZStack {
            LinearGradient(colors: tone.sky(day: day), startPoint: .top, endPoint: .bottom)
            #if canImport(UIKit)
            if !solid, let pair = PRBackdropStore.shared.images(tone, day: day) {
                Image(uiImage: pair.sharp).resizable().scaledToFill()
                    .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity).clipped()
                    .transition(.opacity)
            }
            #endif
            // the veil: deeper at the top (under the header's white type) and at the bottom (under the bar)
            LinearGradient(stops: [.init(color: .black.opacity(day ? 0.22 : 0.34), location: 0),
                                   .init(color: .black.opacity(day ? 0.04 : 0.12), location: 0.34),
                                   .init(color: .black.opacity(day ? 0.10 : 0.20), location: 0.72),
                                   .init(color: .black.opacity(day ? 0.30 : 0.46), location: 1)],
                           startPoint: .top, endPoint: .bottom)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// The frosted copy of the backdrop, as seen through this view's own outline. Lay it under a tile and clip.
public struct PRFrost: View {
    let tone: PRTone
    @Environment(\.prDay) private var day
    @Environment(\.prCanvas) private var canvas
    @Environment(\.accessibilityReduceTransparency) private var solid
    public init(_ tone: PRTone) { self.tone = tone }

    public var body: some View {
        #if canImport(UIKit)
        if !solid, canvas != .zero, let pair = PRBackdropStore.shared.images(tone, day: day) {
            Color.clear.overlay(alignment: .topLeading) {
                Image(uiImage: pair.frost).resizable().scaledToFill()
                    .frame(width: canvas.width, height: canvas.height).clipped()
                    .visualEffect { content, proxy in
                        let f = proxy.frame(in: .global)
                        return content.offset(x: -f.minX, y: -f.minY)
                    }
            }
        } else { flat }
        #else
        flat
        #endif
    }

    private var flat: some View {
        let sky = tone.sky(day: day)
        return LinearGradient(colors: [sky[1], sky[2]], startPoint: .top, endPoint: .bottom)
    }
}

/// Puts the screen's size and the look's day/night into the environment. Mount once, at the root.
public struct PRRoot<Content: View>: View {
    let day: Bool
    @ViewBuilder var content: Content
    public init(day: Bool, @ViewBuilder content: () -> Content) { self.day = day; self.content = content() }
    public var body: some View {
        GeometryReader { geo in
            let full = CGSize(width: geo.size.width + geo.safeAreaInsets.leading + geo.safeAreaInsets.trailing,
                              height: geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom)
            content
                .environment(\.prCanvas, full)
                .environment(\.prDay, day)
        }
    }
}

/// The ground of a page that is not redesigned yet: the whole screen is one sheet of the page's misted glass,
/// so its white text keeps its contrast and its cards (`VKGlass`) read as lighter panes.
public struct PRGround: View {
    @Environment(\.prTone) private var tone
    @Environment(\.prDay) private var day
    public init() {}
    public var body: some View {
        ZStack {
            PRFrost(tone)
            (day ? tone.day : tone.night).opacity(day ? 0.74 : 0.72)
            LinearGradient(colors: [.black.opacity(0.10), .clear, .black.opacity(0.16)], startPoint: .top, endPoint: .bottom)
        }
        .accessibilityHidden(true)
    }
}
