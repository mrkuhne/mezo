import SwiftUI

// The one loading look of Boop (mezo-r36n9.405): bones in the page's own shape, one slow light over all of them.

private struct VKBoneMaskKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// The same bones drawn solid, as the mask of the passing light.
    var vkBoneMask: Bool { get { self[VKBoneMaskKey.self] } set { self[VKBoneMaskKey.self] = newValue } }
}

/// One grey stand-in of a skeleton: a line, a pill or a block.
public struct VKBone: View {
    let width: CGFloat?
    let height: CGFloat
    let radius: CGFloat
    @Environment(\.vkBoneMask) private var mask
    public init(_ width: CGFloat? = nil, height: CGFloat = 14, radius: CGFloat? = nil) {
        self.width = width; self.height = height; self.radius = radius ?? (height <= 34 ? height / 2 : 12)
    }
    public var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous).fill(VK.fg.opacity(mask ? 1 : 0.10))
            .frame(maxWidth: width ?? .infinity).frame(height: height)
    }
}

/// Where the passing light is: one shared clock, so every card's light moves together.
enum VKShimmerPhase {
    static let period: TimeInterval = 1.9
    /// The light's centre in card widths: from off the left edge (−0.4) to off the right one (1.4), then again.
    static func center(at time: TimeInterval) -> Double {
        -0.4 + 1.8 * time.truncatingRemainder(dividingBy: period) / period
    }
}

/// A slow light passing over the bones. Reduce Motion: they stand still.
private struct VKShimmer: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content.overlay {
            if !reduceMotion {
                TimelineView(.animation) { t in
                    let c = VKShimmerPhase.center(at: t.date.timeIntervalSinceReferenceDate)
                    LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: VK.fg.opacity(0.16), location: 0.5),
                                           .init(color: .clear, location: 1)],
                                   startPoint: UnitPoint(x: c - 0.35, y: 0.4), endPoint: UnitPoint(x: c + 0.35, y: 0.6))
                }
                .mask { content.environment(\.vkBoneMask, true) }
                .allowsHitTesting(false)
            }
        }
    }
}

/// A page's loading look: the page's own shapes as bones. It waits 200 ms, so a quick answer never flashes it.
/// Only for a first load with nothing saved on the phone; saved content is never covered.
public struct VKSkeleton<Content: View>: View {
    let label: String
    let content: Content
    @State private var shown = false
    public init(_ label: String, @ViewBuilder content: () -> Content) { self.label = label; self.content = content() }
    public var body: some View {
        content
            .opacity(shown ? 1 : 0)
            .task {
                try? await Task.sleep(for: .milliseconds(200))
                withAnimation(VKMotion.reveal) { shown = true }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .transition(.opacity)
    }
}

/// A skeleton card: the real card's glass, bones inside.
public struct VKSkeletonCard<Content: View>: View {
    let padding: CGFloat
    let content: Content
    public init(padding: CGFloat = 18, @ViewBuilder content: () -> Content) { self.padding = padding; self.content = content() }
    public var body: some View {
        content.modifier(VKShimmer())
            .padding(padding).frame(maxWidth: .infinity, alignment: .leading)
            .background { VKGlass() }
    }
}

public extension View {
    /// The moving light alone, for bones that stand outside a card.
    func vkShimmer() -> some View { modifier(VKShimmer()) }
}

/// A plain page's skeleton: a column of cards with a title and a few lines, as tall as the cards to come.
public struct VKSkeletonList: View {
    let label: String
    let heights: [CGFloat]
    public init(_ label: String, heights: [CGFloat] = [150, 120, 120]) { self.label = label; self.heights = heights }
    public var body: some View {
        VKSkeleton(label) {
            VStack(spacing: VK.gap) {
                ForEach(Array(heights.enumerated()), id: \.offset) { _, h in
                    VKSkeletonCard {
                        VStack(alignment: .leading, spacing: 12) {
                            VKBone(120)
                            if h >= 140 { VKBone(180, height: 28) }
                            VKBone(height: 12)
                            VKBone(210, height: 12)
                        }
                        .frame(minHeight: h - 36, alignment: .topLeading)
                    }
                }
            }
        }
    }
}
