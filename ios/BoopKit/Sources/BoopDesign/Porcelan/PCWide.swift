import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// **Cards run the full width of the screen** (owner, 2026-12-23: „baromira tetszik hogy náluk full screen width
/// minden kártya … ezt meg kéne csinálni mindenhol").
///
/// One rule, kept here: a card that fills its page's column runs out to both screen edges, keeps its rounded corners,
/// and its content starts on the page's margin (`PC.margin`), so a card's words and a bare title above it share one
/// line. A page keeps its side margin as before: titles, bare text, chips, carousels and rows of small tiles stay on
/// it, and need no edit.
///
/// How a card knows: it compares the width it is offered with the screen's (`pcWideWidth`). Offered the whole column
/// (a side margin of at most `PCWide.reach` on each side) it widens; offered less (two tiles side by side, a card in a
/// carousel, a card inside a card) it keeps its frame. The widening happens in layout, in the same pass: nothing is
/// measured after the fact and nothing jumps. The card still reports its old width to the stack around it, so the
/// page's own layout does not change.
///
/// Where it is on: the Porcelán shell turns it on for every main page and everything they push. **A sheet or a cover
/// presented from such a page inherits it**, so what must keep its margin turns it off at its own root (`pcNarrow()`;
/// `pcSheetStyle`, `PCSheetPage`, `PCStepPage` and `PCShowPage` do it themselves). The old look never sets it. Inside
/// a card it is always 0.
public enum PCWide {
    /// The widest side margin a card may be offered and still count as filling its page's column.
    public static let reach: CGFloat = 26

    /// How far a card offered `width` runs out on each side of a screen `screen` wide; 0 = it keeps its frame.
    public static func bleed(width: CGFloat?, screen: CGFloat) -> CGFloat {
        guard screen > 0, let width, width.isFinite, width > 0 else { return 0 }
        let side = (screen - width) / 2
        return side >= 1 && side <= reach ? side : 0
    }

    /// The extra room a widened card leaves beside its content, so that content padded by `padding` starts on the
    /// page's margin; a card with no padding of its own (a photo) fills to the edge.
    public static func inset(padding: CGFloat) -> CGFloat {
        padding > 0 ? Swift.max(0, PC.margin - padding) : 0
    }

    /// The screen's width (the app is portrait only), or 0 where cards never widen. `-pcWide NO` turns the rule off
    /// for a before / after still.
    @MainActor public static var screen: CGFloat {
        #if DEBUG
        if UserDefaults.standard.object(forKey: "pcWide") != nil, !UserDefaults.standard.bool(forKey: "pcWide") { return 0 }
        #endif
        #if canImport(UIKit) && !os(watchOS)
        return UIScreen.main.bounds.width
        #else
        return 0
        #endif
    }
}

private struct PCWideWidthKey: EnvironmentKey { static let defaultValue: CGFloat = 0 }
public extension EnvironmentValues {
    /// The width cards may run out to: the screen's on a Porcelán page, 0 where a card keeps its frame.
    var pcWideWidth: CGFloat {
        get { self[PCWideWidthKey.self] }
        set { self[PCWideWidthKey.self] = newValue }
    }
}

public extension View {
    /// Cards under this view run the full width of the screen when they fill the page's column. Set by the shell on
    /// its pages; a root outside the shell (a cover that is a page of its own) sets it itself.
    @MainActor func pcWidePage() -> some View { environment(\.pcWideWidth, PCWide.screen) }

    /// Cards under this view keep their frame: a swipe row of cards, a conversation, a sheet's inside.
    func pcNarrow() -> some View { environment(\.pcWideWidth, 0) }

    /// Something wrapped around a card that must follow it out to the edges (a zoom source that clips to its own
    /// frame, a button's label): this view takes the full width when it fills the page's column, and the card inside,
    /// offered the whole screen, only moves its content onto the margin.
    func pcWide() -> some View { PCWideSpan { self } }

    /// **A hand-made card**: use it in place of `.background { … }` for the card's surface. `padding` is the side
    /// padding the content already has; the content then starts on the page's margin when the card runs full width.
    func pcCard<Surface: View>(padding: CGFloat = PC.tilePadding, @ViewBuilder surface: () -> Surface) -> some View {
        PCWideCard(inset: PCWide.inset(padding: padding), surface: surface) { self }
    }
}

/// A surface and its content laid out as one card that may run full width (`PCWide`). Every card of the kit is built
/// on it (`PCTile`, `PCWell`, `PCTray`, `PCSceneCard`, `PCAtlasNote`, `PCFieldTray`).
public struct PCWideCard<Surface: View, Content: View>: View {
    @Environment(\.pcWideWidth) private var screen
    var inset: CGFloat
    @ViewBuilder var surface: Surface
    @ViewBuilder var content: Content
    public init(inset: CGFloat = 0, @ViewBuilder surface: () -> Surface, @ViewBuilder content: () -> Content) {
        self.inset = inset; self.surface = surface(); self.content = content()
    }
    public var body: some View {
        PCWideLayout(screen: screen, inset: inset) {
            ZStack { surface }
            // a card inside a card never widens
            ZStack { content }.environment(\.pcWideWidth, 0)
        }
    }
}

/// `pcWide()`: the view itself runs full width; cards inside still know the screen's width.
struct PCWideSpan<Content: View>: View {
    @Environment(\.pcWideWidth) private var screen
    @ViewBuilder var content: Content
    var body: some View {
        PCWideLayout(screen: screen, inset: 0) { ZStack { content } }
    }
}

/// The layout of `PCWideCard`: the first subview is the surface, the second the content. The card answers with the
/// width it was offered, and places both further out when the offer was the page's whole column.
struct PCWideLayout: Layout {
    var screen: CGFloat
    var inset: CGFloat

    struct Fit: Equatable {
        var bleed: CGFloat = 0
        var inset: CGFloat = 0
        var size: CGSize = .zero
    }

    func fit(width: CGFloat?, height: CGFloat?, content: LayoutSubview) -> Fit {
        Self.fit(width: width, screen: screen, inset: inset) {
            content.sizeThatFits(ProposedViewSize(width: $0, height: height))
        }
    }

    /// The decision itself, apart from SwiftUI: `measure` answers the size the content takes when offered a width.
    static func fit(width: CGFloat?, screen: CGFloat, inset: CGFloat, measure: (CGFloat?) -> CGSize) -> Fit {
        // already offered the whole screen (something around it widened, `pcWide()`): only the content steps in
        if inset > 0, screen > 0, let width, abs(width - screen) < 1 {
            let size = measure(width - 2 * inset)
            if size.width >= width - 2 * inset - 0.5 {
                return Fit(bleed: 0, inset: inset, size: CGSize(width: size.width + 2 * inset, height: size.height))
            }
        }
        let bleed = PCWide.bleed(width: width, screen: screen)
        if bleed > 0, let width {
            let inset = Swift.min(inset, bleed)
            let grow = 2 * (bleed - inset)
            let size = measure(width + grow)
            // only a card that takes the whole column widens: one that hugs its content stays where it is
            if size.width >= width + grow - 0.5 {
                return Fit(bleed: bleed, inset: inset, size: CGSize(width: size.width - grow, height: size.height))
            }
        }
        return Fit(size: measure(width))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let content = subviews.last else { return .zero }
        return fit(width: proposal.width, height: proposal.height, content: content).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let content = subviews.last else { return }
        let fit = fit(width: bounds.width, height: proposal.height, content: content)
        let out = fit.bleed
        if subviews.count > 1 {
            subviews[0].place(at: CGPoint(x: bounds.minX - out, y: bounds.minY), anchor: .topLeading,
                              proposal: ProposedViewSize(width: bounds.width + 2 * out, height: bounds.height))
        }
        content.place(at: CGPoint(x: bounds.minX - out + fit.inset, y: bounds.minY), anchor: .topLeading,
                      proposal: ProposedViewSize(width: bounds.width + 2 * (out - fit.inset), height: bounds.height))
    }
}
