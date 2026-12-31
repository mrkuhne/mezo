#if os(iOS)
import Testing
import UIKit
@testable import BoopDesign

/// Whose tap is it (mezo-r36n9.590): the menu's own button, not something lying over the menu.
@MainActor struct PCOpenTapTests {
    private let page = UIView(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
    private let watcher = PCOpenTapView(frame: CGRect(x: 300, y: 100, width: 44, height: 44))

    init() { page.addSubview(watcher) }

    private func touched(_ frame: CGRect) -> UIView {
        let view = UIView(frame: frame)
        page.addSubview(view)
        return view
    }

    @Test func aTapOnTheControlIsFelt() {
        #expect(watcher.isMine(touched(CGRect(x: 298, y: 98, width: 48, height: 48))))
    }

    @Test func aTapOnWhatLiesOverItIsNot() {
        #expect(!watcher.isMine(page))
        #expect(!watcher.isMine(touched(CGRect(x: 0, y: 90, width: 400, height: 60))))
    }

    @Test func aTapElsewhereIsNot() {
        #expect(!watcher.isMine(touched(CGRect(x: 100, y: 100, width: 44, height: 44))))
        #expect(!watcher.isMine(nil))
    }

    @Test func aDisabledControlIsSilent() {
        watcher.on = false
        #expect(!watcher.isMine(touched(CGRect(x: 300, y: 100, width: 44, height: 44))))
    }

    @Test func itListensWithoutTakingTheTouch() {
        let window = UIWindow(frame: page.frame)
        window.addSubview(page)
        #expect(window.gestureRecognizers?.contains(watcher.tap) == true)
        #expect(!watcher.tap.cancelsTouchesInView)
        page.removeFromSuperview()
        #expect(window.gestureRecognizers?.contains(watcher.tap) != true)
    }
}
#endif
