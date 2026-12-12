#if DEBUG
import UIKit

/// DEBUG probe (mezo-r36n9.415): records how long the main thread takes between two display frames while the Ma page
/// scrolls. `-maScrollProbe YES` drives the scroll view itself at a steady speed, down and up twice;
/// `-maScrollProbe passive` only listens for 45 seconds while real swipes move the page (those go through the scroll
/// phases, so anything that reacts to "the page is moving" takes part). The result lands in the app's
/// Documents/scroll-probe.json. It measures the main thread (layout, scroll effects), not the GPU: a comparison
/// between builds on one machine, never an absolute number for a phone.
@MainActor final class MaScrollProbe: NSObject {
    static let shared = MaScrollProbe()
    private var link: CADisplayLink?
    private weak var scroll: UIScrollView?
    private var last: CFTimeInterval = 0
    private var deltas: [Double] = []
    /// The slow frames: which pass (0 = first way down), where on the page, how long.
    private var slowAt: [[Double]] = []
    private var y: CGFloat = 0, dir: CGFloat = 1, turns = 0
    private let speed: CGFloat = 1400   // points a second: a brisk flick

    private var passive = false
    private var lastY: CGFloat = 0
    private var began: CFTimeInterval = 0

    func start(passive: Bool = false) {
        self.passive = passive
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [self] in begin() }
    }

    private func begin() {
        let window = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        guard let window, let s = Self.tallest(in: window) else { write(["error": "no scroll view"]); return }
        scroll = s
        y = -s.adjustedContentInset.top
        let l = CADisplayLink(target: self, selector: #selector(tick(_:)))
        l.add(to: .main, forMode: .common)
        link = l
    }

    /// The tallest vertical scroll view on screen: the page itself, not a carousel inside it.
    private static func tallest(in root: UIView) -> UIScrollView? {
        var best: UIScrollView?
        func walk(_ v: UIView) {
            if let s = v as? UIScrollView, s.bounds.width > 300, s.contentSize.height > s.bounds.height * 1.5,
               s.contentSize.height > (best?.contentSize.height ?? 0) { best = s }
            v.subviews.forEach(walk)
        }
        walk(root)
        return best
    }

    @objc private func tick(_ l: CADisplayLink) {
        guard let s = scroll else { finish(); return }
        if passive {
            // only frames in which the page moved count; a frame is slow from 25 ms
            let dt = last > 0 ? l.timestamp - last : 1.0 / 60
            if began == 0 { began = l.timestamp; lastY = s.contentOffset.y }
            let now = s.contentOffset.y
            if last > 0, abs(now - lastY) > 0.5 {
                deltas.append(dt * 1000)
                if dt * 1000 > 25 { slowAt.append([0, Double(now.rounded()), (dt * 1000).rounded()]) }
            }
            lastY = now
            last = l.timestamp
            if l.timestamp - began > 45 { finish() }
            return
        }
        let dt = last > 0 ? l.timestamp - last : 1.0 / 60
        if last > 0 {
            deltas.append(dt * 1000)
            if dt * 1000 > 25 { slowAt.append([Double(turns), Double(y.rounded()), (dt * 1000).rounded()]) }
        }
        last = l.timestamp
        let top = -s.adjustedContentInset.top
        let bottom = max(top, s.contentSize.height - s.bounds.height + s.adjustedContentInset.bottom)
        y += dir * speed * CGFloat(dt)
        if y >= bottom { y = bottom; dir = -1; turns += 1 } else if y <= top { y = top; dir = 1; turns += 1 }
        s.setContentOffset(CGPoint(x: 0, y: y), animated: false)
        if turns >= 4 { finish() }
    }

    private func finish() {
        link?.invalidate()
        link = nil
        let n = deltas.count
        guard n > 10 else { write(["error": "too few frames"]); return }
        let nominal = 1000.0 / Double(scroll?.window?.screen.maximumFramesPerSecond ?? 60)
        let sorted = deltas.sorted(), total = deltas.reduce(0, +)
        let slow = deltas.filter { $0 > nominal * 1.5 }
        write([
            "frames": n, "nominalMs": nominal, "avgMs": total / Double(n), "p95Ms": sorted[Int(Double(n - 1) * 0.95)],
            "worstMs": sorted[n - 1], "slowFrames": slow.count,
            "slowMsPerSecond": slow.map { $0 - nominal }.reduce(0, +) / (total / 1000),
            "contentHeight": Double(scroll?.contentSize.height ?? 0), "slowAt": slowAt,
        ])
    }

    private func write(_ result: [String: Any]) {
        guard let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first,
              let data = try? JSONSerialization.data(withJSONObject: result, options: [.sortedKeys]) else { return }
        try? data.write(to: dir.appendingPathComponent("scroll-probe.json"))
    }
}
#endif
