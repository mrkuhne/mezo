import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - loading

/// A frost shimmer: one soft light sweeping across; still under Reduce Motion.
private struct ZMShimmer: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduce
    func body(content: Content) -> some View {
        if reduce { content } else {
            content.overlay {
                TimelineView(.animation) { t in
                    let phase = t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.8) / 1.8
                    GeometryReader { g in
                        LinearGradient(colors: [.clear, .white.opacity(0.22), .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: g.size.width * 0.5)
                            .offset(x: (g.size.width * 1.5) * phase - g.size.width * 0.5)
                    }
                }
                .mask(content)
                .allowsHitTesting(false)
            }
        }
    }
}

public extension View { func zmShimmer() -> some View { modifier(ZMShimmer()) } }

/// A placeholder bone.
public struct ZMBone: View {
    let width: CGFloat?
    let height: CGFloat
    public init(_ width: CGFloat? = nil, height: CGFloat = 12) { self.width = width; self.height = height }
    public var body: some View {
        RoundedRectangle(cornerRadius: height <= 34 ? height / 2 : 12, style: .continuous)
            .fill(ZM.frost.opacity(0.7))
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
    }
}

/// A loading tile: the real tile surface with bones, shimmering. Only for a first load with nothing cached.
public struct ZMSkeletonTile: View {
    let height: CGFloat
    let style: ZMTileStyle
    public init(height: CGFloat = 140, style: ZMTileStyle = .milk) { self.height = height; self.style = style }
    public var body: some View {
        ZMTile(style) {
            VStack(alignment: .leading, spacing: 10) {
                ZMBone(70, height: 9)
                ZMBone(150, height: 26)
                Spacer(minLength: 0)
                ZMBone(height: 10)
                ZMBone(120, height: 10)
            }
            .frame(height: height - 32, alignment: .topLeading)
        }
        .zmShimmer()
        .accessibilityHidden(true)
    }
}

// MARK: - empty / error

/// An empty state: a quiet line drawing, a title, one sentence, at most one action.
public struct ZMEmptyTile: View {
    let glyph: ZMGlyph
    let title: String
    let text: String
    let action: (title: String, run: () -> Void)?
    public init(glyph: ZMGlyph, title: String, text: String, action: (title: String, run: () -> Void)? = nil) {
        self.glyph = glyph; self.title = title; self.text = text; self.action = action
    }
    public var body: some View {
        ZMTile(.tinted, padding: 20) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack {
                    Circle().strokeBorder(ZM.glacier.opacity(0.35), style: .init(lineWidth: 1, dash: [3, 3]))
                    ZMGlyphView(glyph, size: 22).foregroundStyle(ZM.glacier)
                }
                .frame(width: 48, height: 48)
                Text(title).font(.headline).zmInk(.primary)
                Text(text).font(.subheadline).zmInk(.secondary).fixedSize(horizontal: false, vertical: true)
                if let action { ZMButton(action.title, kind: .primary, action: action.run).padding(.top, 4) }
            }
        }
    }
}

/// An error state: what happened, in plain words, and a retry.
public struct ZMErrorTile: View {
    let text: String
    let offline: Bool
    let retry: (() -> Void)?
    public init(_ text: String, offline: Bool = false, retry: (() -> Void)? = nil) { self.text = text; self.offline = offline; self.retry = retry }
    public var body: some View {
        ZMTile(.milk, padding: 14) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(ZM.watch.opacity(0.16))
                    ZMGlyphView(offline ? .wave : .close, size: 16, weight: 1.8).foregroundStyle(ZM.watch)
                }
                .frame(width: 34, height: 34)
                Text(text).font(.subheadline).zmInk(.secondary).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                if let retry { ZMButton("Újra", kind: .quiet, action: retry) }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - window tile (a winter landscape as a window into the page)

public enum ZMScene: String, CaseIterable, Sendable { case ma, etel, naplo, edzes, test }

/// A window tile: a toned winter scene (a bundled picture when there is one, otherwise a drawn ridge-and-pines scene
/// in the kit's colours), a scrim so white text stays readable, content laid over it. The scene shows the inner
/// weather (round 2 §1): `weather` when given, otherwise the environment's `zmWeather` (the selected day's), else calm.
public struct ZMWindow<Content: View>: View {
    let scene: ZMScene
    let height: CGFloat
    let weather: ZMWeather?
    let veil: Double
    let content: Content
    @Environment(\.zmWeather) private var shared
    public init(_ scene: ZMScene, height: CGFloat = 180, weather: ZMWeather? = nil, veil: Double = 0.66, @ViewBuilder content: () -> Content) {
        self.scene = scene; self.height = height; self.weather = weather; self.veil = veil; self.content = content()
    }
    public var body: some View {
        ZStack(alignment: .bottomLeading) {
            ZMWindowArt(scene: scene, weather: weather ?? shared)
            // a slate veil over the lower half, so white words read over snow as well as over pines
            LinearGradient(stops: [.init(color: .clear, location: 0.36),
                                   .init(color: ZM.hex(0x0B1A28, veil * 0.42), location: 0.62),
                                   .init(color: ZM.hex(0x0B1A28, veil), location: 1)],
                           startPoint: .top, endPoint: .bottom)
            content.padding(16).environment(\.zmOnSlate, false).foregroundStyle(.white)
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: ZM.radius, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: ZM.radius, style: .continuous).strokeBorder(.white.opacity(0.18), lineWidth: 1) }
        .shadow(color: ZM.milkShade, radius: 8, y: 3)
    }
}

/// The picture of a window: the bundled `zm-<scene>` image (toned, the weather's atmosphere laid over it) or the drawn
/// scene with its full weather. `weather` nil = calm.
public struct ZMWindowArt: View {
    let scene: ZMScene
    let weather: ZMWeather?
    public init(scene: ZMScene, weather: ZMWeather? = nil) { self.scene = scene; self.weather = weather }
    public var body: some View {
        #if canImport(UIKit)
        if let ui = UIImage(named: "zm-\(scene.rawValue)", in: .module, compatibleWith: nil) {
            Image(uiImage: ui).resizable().scaledToFill()
                .saturation(0.82).brightness(-0.04)
                .overlay { ZMWeatherOverlay(weather: weather) }
                .accessibilityHidden(true)
        } else { ZMDrawnScene(scene: scene, weather: weather) }
        #else
        ZMDrawnScene(scene: scene, weather: weather)
        #endif
    }
}

// MARK: - board helpers

/// Two tiles side by side (a 1:1 or 3:2 split, equal heights); one column at accessibility Dynamic Type sizes.
public struct ZMPair<A: View, B: View>: View {
    let ratio: CGFloat
    let a: A
    let b: B
    @Environment(\.dynamicTypeSize) private var type
    public init(ratio: CGFloat = 0.5, @ViewBuilder a: () -> A, @ViewBuilder b: () -> B) { self.ratio = ratio; self.a = a(); self.b = b() }
    public var body: some View {
        if type.isAccessibilitySize {
            VStack(spacing: ZM.gap) { a; b }
        } else {
            ZMSplit(ratio: ratio, gap: ZM.gap) { a; b }
        }
    }
}

/// The split layout: widths by ratio, height = the taller child, both children offered that height.
public struct ZMSplit: Layout {
    var ratio: CGFloat
    var gap: CGFloat
    public init(ratio: CGFloat, gap: CGFloat) { self.ratio = ratio; self.gap = gap }
    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 360
        let wa = (w - gap) * ratio, wb = w - gap - wa
        let hs = subviews.enumerated().map { i, v in v.sizeThatFits(.init(width: i == 0 ? wa : wb, height: nil)).height }
        return CGSize(width: w, height: hs.max() ?? 0)
    }
    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let wa = (bounds.width - gap) * ratio, wb = bounds.width - gap - wa
        for (i, v) in subviews.enumerated() {
            let x = i == 0 ? bounds.minX : bounds.minX + wa + gap
            v.place(at: CGPoint(x: x, y: bounds.minY), proposal: .init(width: i == 0 ? wa : wb, height: bounds.height))
        }
    }
}
