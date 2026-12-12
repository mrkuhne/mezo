import SwiftUI

/// The page rhythm's shared pieces (owner 2026-12-10, mezo-r36n9.342): full-width scenes that melt into the page and
/// bare carousels with dots under them (#221). Cards stay for many facts at once; these are for one strong element.

/// A bare carousel with dots under it (#221), full-bleed out of a 16-pt padded page. Folds to a stack at huge type.
/// `fullBleed`: edge-to-edge pages (one scene per screen width, no gap, paging) instead of peeking cards.
public struct VKSceneCarousel<Item: Identifiable, Page: View>: View {
    let items: [Item]
    let widthFraction: CGFloat
    let height: CGFloat?
    let fullBleed: Bool
    /// The page's margin the cards line up with (the Graphite pages use 22).
    let inset: CGFloat
    let page: (Item) -> Page
    @State private var current: Item.ID?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(items: [Item], widthFraction: CGFloat = 0.88, height: CGFloat? = nil, fullBleed: Bool = false,
                inset: CGFloat = 16, @ViewBuilder page: @escaping (Item) -> Page) {
        self.items = items; self.widthFraction = widthFraction; self.height = height; self.fullBleed = fullBleed
        self.inset = inset
        self.page = page
    }

    public var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: VK.gap) { ForEach(items) { page($0) } }
        } else {
            VStack(spacing: 12) {
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: fullBleed ? 0 : 12) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                            page(item)
                                // fixed height only at default-ish sizes; bigger text grows the page instead of clipping
                                .frame(height: typeSize > .large ? nil : height)
                                .frame(minHeight: typeSize > .large ? height : nil, alignment: .top)
                                .containerRelativeFrame(.horizontal) { w, _ in fullBleed ? w : max(140, (w - inset * 2) * widthFraction) }
                                .id(item.id)
                                .accessibilityElement(children: .contain)
                                .accessibilityLabel("\(i + 1). / \(items.count)")
                        }
                    }
                    .scrollTargetLayout()
                    .padding(.horizontal, fullBleed ? 0 : inset)
                }
                .scrollTargetBehavior(.viewAligned(limitBehavior: fullBleed ? .always : .automatic))
                .scrollPosition(id: $current, anchor: .leading)
                .scrollIndicators(.hidden)
                // Living Atlas (mezo-r36n9.415): the cards carry their own depth, so their shadows must not be cut
                .scrollClipDisabled(VKLook.current.atlas)
                .padding(.horizontal, -inset)
                if items.count > 1 {
                    HStack(spacing: 6) {
                        ForEach(items) { it in
                            Capsule().fill(it.id == current ? (VKLook.current.grafit ? GR.forest : VK.ink)
                                                            : (VKLook.current.grafit ? GR.track : VK.ink3.opacity(0.6)))
                                .frame(width: it.id == current ? 18 : 6, height: 6)
                        }
                    }
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: current)
                    .accessibilityHidden(true)
                }
            }
            .onAppear { if current == nil { current = items.first?.id } }
            .onChange(of: items.map(\.id)) { _, ids in if let c = current, !ids.contains(c) { current = ids.first } }
        }
    }
}

extension View {
    /// Soft in and out at the top and bottom: a full-width scene melts into the page instead of ending on a hard edge.
    public func vkSceneFade() -> some View {
        mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.16),
                                    .init(color: .black, location: 0.80), .init(color: .clear, location: 1)],
                            startPoint: .top, endPoint: .bottom))
    }
}

/// A soft colour band edge to edge with a glow in the top corner — the ground of a full-width scene.
public struct VKSceneBand: View {
    let a: Color
    let b: Color
    public init(_ a: Color, _ b: Color) { self.a = a; self.b = b }
    public var body: some View {
        LinearGradient(colors: [a.opacity(0.0), a.opacity(0.28), b.opacity(0.14), a.opacity(0.0)], startPoint: .top, endPoint: .bottom)
            .overlay(alignment: .topTrailing) { Circle().fill(a.opacity(0.22)).frame(width: 280).blur(radius: 80).offset(x: 90, y: 0) }
    }
}

/// A scene's small spaced capital label („ALVÁS · TEGNAP ÉJJEL”).
public struct VKEyebrow: View {
    let text: String
    let color: Color
    public init(_ text: String, _ color: Color) { self.text = text; self.color = color }
    public var body: some View {
        // Living Atlas (mezo-r36n9.415): no shouting capitals, no wide tracking
        if VKLook.current.atlas { Text(text).font(.caption.weight(.bold)).foregroundStyle(color) }
        else { Text(text.uppercased()).font(.caption.weight(.bold)).tracking(1.6).foregroundStyle(color) }
    }
}
