import SwiftUI
#if os(iOS)
import UIKit
#endif

// The one page transition of Boop (mezo-r36n9.358, owner 2026-12-10): a page opened from a card zooms out of that
// card and closes back into it; a page opened from a row or a button is a system push; every pushed page swipes back
// (left edge, or anywhere on the content on iOS 26). Sheets and full-screen flows are not pages and stay as they are.
//
// Use: the navigation stack sets `.vkZoomScope(ns)`; the card says `.vkZoomSource(id)`; the destination page says
// `.vkZoomPage(id)` (same id) and `.vkPage()`. With Reduce Motion the zoom falls back to the plain push.

private struct VKZoomNamespaceKey: EnvironmentKey { static let defaultValue: Namespace.ID? = nil }

public extension EnvironmentValues {
    /// The zoom namespace of the nearest Boop navigation stack (nil outside one: cards then simply do not zoom).
    var vkZoom: Namespace.ID? {
        get { self[VKZoomNamespaceKey.self] }
        set { self[VKZoomNamespaceKey.self] = newValue }
    }
}

public extension View {
    /// Makes `ns` the zoom namespace for everything inside this navigation stack.
    func vkZoomScope(_ ns: Namespace.ID) -> some View { environment(\.vkZoom, ns) }

    /// Marks a card as the place its page zooms out of (and back into). `id` must equal the page's `vkZoomPage` id.
    /// The clip shape stays on the card while it is on screen; its radius is clamped to half the card's shorter side
    /// (`VKZoomClip.radius`), because a larger one degenerated the rounded rectangle into a diamond (mezo-r36n9.373/.375).
    func vkZoomSource<ID: Hashable>(_ id: ID, radius: CGFloat = VK.cardRadius) -> some View {
        modifier(VKZoomSource(id: AnyHashable(id), radius: radius))
    }

    /// The page side of a card zoom. Without a matching source on screen the system falls back to a plain push.
    func vkZoomPage<ID: Hashable>(_ id: ID) -> some View { modifier(VKZoomPage(id: AnyHashable(id))) }

    /// Every pushed Boop page: our pages draw their own back button, so the system bar and the tab bar are hidden,
    /// and the system swipe-back is kept alive anyway.
    func vkPage() -> some View {
        #if os(iOS)
        self
            .toolbar(.hidden, for: .navigationBar)
            .toolbarVisibility(.hidden, for: .tabBar)
            .background { VKSwipeBack().frame(width: 0, height: 0).accessibilityHidden(true) }
        #else
        self
        #endif
    }
}

private struct VKZoomSource: ViewModifier {
    let id: AnyHashable
    let radius: CGFloat
    @Environment(\.vkZoom) private var ns
    @Environment(\.pcWideWidth) private var wide
    @State private var size: CGSize = .zero
    func body(content: Content) -> some View {
        if let ns, wide > 0 {
            // A Porcelán page whose cards run full width (`PCWide`): the source clips to its own frame, so the source
            // itself has to run out to the edges, or it would cut the card it carries.
            source(content, ns).pcWide()
        } else if let ns {
            source(content, ns)
        } else {
            content
        }
    }
}

private extension VKZoomSource {
    func source(_ content: Content, _ ns: Namespace.ID) -> some View {
        // matchedTransitionSource accepts only a RoundedRectangle, so the radius is clamped from the measured size.
        content
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .matchedTransitionSource(id: id, in: ns) {
                $0.clipShape(RoundedRectangle(cornerRadius: VKZoomClip.radius(radius, for: size)))
            }
    }
}

/// The zoom source's clip radius: never more than half the card's shorter side, whatever the caller asks for, so a
/// card can never render as a diamond (mezo-r36n9.373 → .375). Before the card is measured it is 0.
enum VKZoomClip {
    static func radius(_ radius: CGFloat, for size: CGSize) -> CGFloat {
        max(0, min(radius, min(size.width, size.height) / 2))
    }
}

private struct VKZoomPage: ViewModifier {
    let id: AnyHashable
    @Environment(\.vkZoom) private var ns
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        #if os(iOS)
        if let ns, !reduceMotion {
            content.navigationTransition(.zoom(sourceID: id, in: ns))
        } else {
            content
        }
        #else
        content
        #endif
    }
}

#if os(iOS)
/// Hiding the navigation bar switches off UIKit's edge swipe-back; this puts it back, guarded so the root page can
/// never start a pop (a pop gesture on the root freezes the stack).
struct VKSwipeBack: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Probe { Probe() }
    func updateUIViewController(_ vc: Probe, context: Context) {}

    final class Probe: UIViewController {
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let nav = navigationController, let pop = nav.interactivePopGestureRecognizer else { return }
            PCPopHaptic.attach(to: nav, pop)
            if !(pop.delegate is VKSwipeBackGuard) {
                let guardian = VKSwipeBackGuard(nav: nav)
                objc_setAssociatedObject(nav, &VKSwipeBackGuard.key, guardian, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
                pop.delegate = guardian
            }
            pop.isEnabled = true
        }
    }
}

/// The edge swipe back is felt when it goes through: a swipe he lets go of half-way is silent. One per navigation, for the
/// room helper of Ma too (`RoomSwipeBack`).
@MainActor public final class PCPopHaptic: NSObject {
    nonisolated(unsafe) private static var key: UInt8 = 0
    private weak var nav: UINavigationController?

    public static func attach(to nav: UINavigationController, _ pop: UIGestureRecognizer) {
        guard objc_getAssociatedObject(nav, &key) == nil else { return }
        let me = PCPopHaptic()
        me.nav = nav
        objc_setAssociatedObject(nav, &key, me, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        pop.addTarget(me, action: #selector(swiped(_:)))
    }

    @objc private func swiped(_ g: UIGestureRecognizer) {
        guard g.state == .began else { return }
        // the pop starts in the same event, maybe after this target: look once it is running
        DispatchQueue.main.async { [weak self] in
            self?.nav?.transitionCoordinator?.notifyWhenInteractionChanges { if !$0.isCancelled { PCHaptics.play(.choice) } }
        }
    }
}

final class VKSwipeBackGuard: NSObject, UIGestureRecognizerDelegate {
    nonisolated(unsafe) static var key: UInt8 = 0
    weak var nav: UINavigationController?
    init(nav: UINavigationController) { self.nav = nav }
    func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        guard let nav else { return false }
        return nav.viewControllers.count > 1 && nav.transitionCoordinator == nil
    }
    /// The system's own rule, lost with its delegate: a scrolling row under the finger waits until it is clear that this
    /// is no edge swipe. Without it a row of chips or cards running to the edge swallows the way back.
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
        other.view is UIScrollView && other is UIPanGestureRecognizer
    }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        false
    }
}
#else
struct VKSwipeBack: View { var body: some View { EmptyView() } }
#endif
