import SwiftUI
#if os(iOS)
import UIKit

public extension View {
    /// On a `Menu` or a compact `DatePicker`: its opening is felt. The system's own control takes that touch, so neither a
    /// button style nor a SwiftUI gesture sees it (tried in the simulator, mezo-r36n9.590).
    func pcOpenTap() -> some View { background(PCOpenTap().accessibilityHidden(true)) }
}

/// Watches the taps on the control in front of it. It only listens: the control gets the touch as before.
private struct PCOpenTap: UIViewRepresentable {
    func makeUIView(context: Context) -> PCOpenTapView { PCOpenTapView() }
    func updateUIView(_ view: PCOpenTapView, context: Context) { view.on = context.environment.isEnabled }
}

final class PCOpenTapView: UIView, UIGestureRecognizerDelegate {
    var on = true
    private(set) lazy var tap: UITapGestureRecognizer = {
        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped))
        tap.cancelsTouchesInView = false
        tap.delaysTouchesEnded = false
        tap.delegate = self
        return tap
    }()

    override func willMove(toWindow window: UIWindow?) {
        super.willMove(toWindow: window)
        tap.view?.removeGestureRecognizer(tap)
        window?.addGestureRecognizer(tap)
    }

    @objc private func tapped() { PCHaptics.play(.tap) }

    /// The touch went to the control itself: a view no larger than this one, in its place. A sheet, the bar or anything else
    /// lying over it gets its touches on a larger view.
    func isMine(_ touched: UIView?) -> Bool {
        guard on, let touched else { return false }
        return bounds.insetBy(dx: -12, dy: -12).contains(touched.convert(touched.bounds, to: self))
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool { isMine(touch.view) }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
}
#else
public extension View { func pcOpenTap() -> some View { self } }
#endif
