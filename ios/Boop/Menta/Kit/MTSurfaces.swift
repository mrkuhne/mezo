import SwiftUI
import UIKit

/// The ground every Menta page stands on: mint in the top-left, milk in the middle, the page's warm tone in the
/// bottom-right. Three gradients, no blur, nothing animated — it costs nothing while the page scrolls.
struct MTGround: View {
    var tone: MTTone = .ma
    var body: some View {
        ZStack {
            MT.groundMid
            LinearGradient(colors: [MT.groundMint, MT.groundMid.opacity(0), tone.warm],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [MT.groundMint, MT.groundMint.opacity(0)], center: .init(x: 0.05, y: 0.0),
                           startRadius: 0, endRadius: 420)
            RadialGradient(colors: [tone.warm, tone.warm.opacity(0)], center: .init(x: 1.0, y: 0.78),
                           startRadius: 0, endRadius: 460)
        }
        .ignoresSafeArea()
        .animation(MTMotion.nav, value: tone)
        .accessibilityHidden(true)
    }
}

extension View {
    /// The milk-glass slab: a translucent fill, a lit hairline on top and one soft drop. Flat on purpose — no blur
    /// behind (the ground is a gradient, a blur of it is invisible and would only cost frames).
    func mtMilk(radius: CGFloat = MT.rCard, strong: Bool = false, shadow: Bool = true) -> some View {
        background {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(strong ? MT.milkStrong : MT.milk)
                .overlay {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(LinearGradient(colors: [MT.milkEdge, MT.milkEdge.opacity(0.25)],
                                                     startPoint: .top, endPoint: .bottom), lineWidth: 1)
                }
                .shadow(color: shadow ? MT.shade(0.07) : .clear, radius: 16, y: 8)
        }
    }

    /// A tinted slab: the soft side of a data tone (a warning, a highlight). Used sparingly — one per page at most.
    func mtTint(_ ink: MTInk, radius: CGFloat = MT.rCard) -> some View {
        background {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(ink.soft)
                .overlay {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(MT.milkEdge.opacity(0.6), lineWidth: 1)
                }
        }
    }

    /// The frosted bar material: for the things that float over a scrolling page (bottom bar, compact header).
    func mtFrost<S: InsettableShape>(in shape: S) -> some View {
        background {
            shape.fill(.ultraThinMaterial)
                .overlay { shape.fill(MT.milk) }
                .overlay { shape.strokeBorder(MT.milkEdge, lineWidth: 1) }
                .shadow(color: MT.shade(0.12), radius: 18, y: 8)
        }
    }

    /// The page's side margin.
    func mtMargin() -> some View { padding(.horizontal, MT.margin) }

    /// A staggered entrance: the n-th block fades in and rises 14 pt, once, when the page first appears.
    func mtAppear(_ index: Int = 0) -> some View { modifier(MTAppear(index: index)) }

    /// Press feedback for anything tappable that is not an `MTPill`: a small dip, back on release.
    func mtPressable() -> some View { buttonStyle(MTPressStyle()) }
}

private struct MTAppear: ViewModifier {
    let index: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduce ? 0 : 14)
            .onAppear {
                guard !shown else { return }
                withAnimation(MTMotion.pick(MTMotion.nav, reduce: reduce).delay(Double(min(index, 8)) * MTMotion.stagger)) {
                    shown = true
                }
            }
    }
}

struct MTPressStyle: ButtonStyle {
    var dip: CGFloat = 0.97
    @Environment(\.accessibilityReduceMotion) private var reduce
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduce ? dip : 1)
            .opacity(configuration.isPressed ? 0.86 : 1)
            .animation(MTMotion.press, value: configuration.isPressed)
    }
}

/// **The object**: one of the family's cut-out still-lifes with its own soft contact shadow. The objects carry the
/// colour of the product; the interface around them stays ink, milk and one green. Decorative by default (hidden
/// from VoiceOver): the text next to it says what it is.
///
/// Names are the asset names without the `mt-` prefix (`MTArt.all`). A missing asset draws nothing — the layout
/// never depends on the picture.
struct MTObject: View {
    let name: String
    var size: CGFloat = 96
    /// The floor shadow; off when the object sits inside a small tile.
    var grounded: Bool = true

    var body: some View {
        Group {
            if let image = MTArt.image(name) {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: size, height: size)
                    .background(alignment: .bottom) {
                        if grounded {
                            Ellipse()
                                .fill(MT.shade(0.22))
                                .frame(width: size * 0.62, height: size * 0.10)
                                .blur(radius: size * 0.06)
                                .offset(y: size * 0.02)
                        }
                    }
            } else {
                Color.clear.frame(width: size, height: size)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The asset family (`MentaArt.xcassets`, 56 objects, generated once — see the asset manifest in
/// `docs/superpowers/research/atlas-menta/lab/manifest/assets.json`).
enum MTArt {
    static let all: [String] = [
        "avocado", "bag", "ball", "banana", "basket", "basket-empty", "bell", "blanket", "book", "bottle", "bowl", "box",
        "breakfast", "calendar", "camera", "candle", "clipboard", "clock", "coffee", "cookbook", "cutlery", "dinner",
        "dumbbell", "figure-f", "figure-m", "figure-n", "gift", "glass", "heart", "hourglass", "jars", "kettlebell",
        "lamp", "mask", "mat", "medal", "mint", "notebook", "notepad", "pan", "peach", "pills", "pillow", "plate",
        "rope", "scale", "smoothie", "snack", "sneakers", "sprout", "stopwatch", "tape", "thermometer", "towel",
        "watch", "wine",
    ]

    static func image(_ name: String) -> UIImage? { UIImage(named: "mt-\(name)") }

    /// The body figure for a profile: `"M"` / `"F"` from the server's biometric profile, anything else (unknown,
    /// not set) is the wooden mannequin. Never guessed from a name or a picture.
    static func figure(sex: String?) -> String {
        switch sex?.uppercased() {
        case "M": "figure-m"
        case "F": "figure-f"
        default: "figure-n"
        }
    }
}

/// A squircle tile with one object and a label under it — the „category” tile of the reference, used for doors
/// (quick capture, sub-areas). The whole tile is one button.
struct MTTile: View {
    let object: String
    let title: String
    var badge: String? = nil
    let action: () -> Void

    var body: some View {
        Button { MTHaptic.tick(); action() } label: {
            VStack(spacing: MT.s2) {
                MTObject(name: object, size: 46, grounded: false)
                    .frame(maxWidth: .infinity)
                    .frame(height: 68)
                    .mtMilk(radius: MT.rTile, strong: true, shadow: false)
                    .overlay(alignment: .topTrailing) {
                        if let badge {
                            Text(badge).font(MT.over).foregroundStyle(MT.onLeaf)
                                .padding(.horizontal, 6).padding(.vertical, 3)
                                .background(MT.leaf, in: .capsule)
                                .offset(x: 4, y: -4)
                        }
                    }
                Text(title).font(MT.caption).foregroundStyle(MT.ink2).lineLimit(1).minimumScaleFactor(0.8)
            }
            .contentShape(.rect)
        }
        .mtPressable()
        .accessibilityLabel(title)
    }
}

/// A slab with an object overflowing its top-right corner — the reference's signature composition. The content
/// keeps clear of the object with `objectRoom`.
struct MTObjectSlab<Content: View>: View {
    let object: String
    var objectSize: CGFloat = 124
    /// How far the object rises above the slab's top edge.
    var lift: CGFloat = 28
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(MT.s5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .mtMilk(radius: MT.rHero)
            .overlay(alignment: .topTrailing) {
                MTObject(name: object, size: objectSize)
                    .offset(x: 6, y: -lift)
                    .allowsHitTesting(false)
            }
            .padding(.top, lift)
    }
}
