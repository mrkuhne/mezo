#if DEBUG
import QuartzCore
import Foundation

/// Simulator review of motion: counts the main thread's frames during one move and logs the late ones
/// (`-pcSlide YES`, see `PorcelanShell.slideTour`). Read it with `simctl spawn … log show` or `simctl launch --console`.
@MainActor final class PorcelanProbe: NSObject {
    private var link: CADisplayLink?
    private var stamps: [CFTimeInterval] = []
    private var began: CFTimeInterval = 0

    /// Runs `move`, watches `seconds`, prints one line: the longest gaps between frames and when they came.
    func measure(_ name: String, seconds: Double = 0.7, _ move: () -> Void) async {
        stamps = []
        let l = CADisplayLink(target: self, selector: #selector(tick))
        l.add(to: .main, forMode: .common)
        link = l
        began = CACurrentMediaTime()
        move()
        try? await Task.sleep(for: .seconds(seconds))
        l.invalidate()
        var last = began
        var gaps: [(at: Double, ms: Double)] = []
        for s in stamps { gaps.append(((last - began) * 1000, (s - last) * 1000)); last = s }
        let late = gaps.filter { $0.ms > 25 }
        let lost = late.reduce(0) { $0 + $1.ms - 16.7 }
        print("PCSLIDE \(name): frames \(stamps.count), longest \(Int(gaps.map(\.ms).max() ?? 0)) ms, lost \(Int(lost)) ms | "
              + late.map { "\(Int($0.ms))@\(Int($0.at))" }.joined(separator: " "))
        fflush(stdout)
    }

    @objc private func tick(_ l: CADisplayLink) { stamps.append(CACurrentMediaTime()) }
}
#endif
