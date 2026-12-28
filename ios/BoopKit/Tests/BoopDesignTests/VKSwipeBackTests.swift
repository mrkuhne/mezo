#if os(iOS)
import Testing
import UIKit
@testable import BoopDesign

/// The edge swipe back wins over a row that scrolls sideways under the finger (`mezo-r36n9.567`): on Étel · Keresés
/// the filter chips swallowed it, because our delegate left out the system's rule.
@MainActor struct VKSwipeBackTests {
    private func rule(_ other: UIGestureRecognizer) -> Bool? {
        let nav = UINavigationController(rootViewController: UIViewController())
        let guardian: any UIGestureRecognizerDelegate = VKSwipeBackGuard(nav: nav)
        return guardian.gestureRecognizer?(UIScreenEdgePanGestureRecognizer(), shouldBeRequiredToFailBy: other)
    }

    @Test func aSidewaysRowWaitsForTheEdgeSwipe() {
        let row = UIScrollView()   // held: a recogniser keeps its view only weakly
        #expect(rule(row.panGestureRecognizer) == true)
        withExtendedLifetime(row) {}
    }

    @Test func aTapDoesNotWait() {
        #expect(rule(UITapGestureRecognizer()) != true)
    }
}
#endif
