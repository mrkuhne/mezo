import SwiftUI

/// The route up the Edzés window (Atlas · Zúzmara, mezo-r36n9.439): one curve from the clearing at the lower left to the
/// summit at the upper right, in unit coordinates of the window. The scene draws it as a faint snow track; the page lays
/// today's exercises on it as numbered stations, so both use this one table.
public enum ZMEdzesRoute {
    /// The bends of the route (x, y as fractions of the window), foot first, summit last.
    static let bends: [CGPoint] = [CGPoint(x: 0.11, y: 0.81), CGPoint(x: 0.28, y: 0.64), CGPoint(x: 0.48, y: 0.71),
                                   CGPoint(x: 0.66, y: 0.46), CGPoint(x: 0.78, y: 0.36), CGPoint(x: 0.885, y: 0.17)]

    /// The summit the route ends on (the high peak at the right).
    public static let summit = bends[bends.count - 1]

    /// The smooth route as a polyline of many points (Catmull-Rom through the bends), in unit coordinates.
    public static let curve: [CGPoint] = {
        let p = [bends[0]] + bends + [bends[bends.count - 1]]
        var out: [CGPoint] = []
        for i in 1..<(p.count - 2) {
            for s in 0..<16 {
                let t = CGFloat(s) / 16, t2 = t * t, t3 = t2 * t
                func c(_ a: CGFloat, _ b: CGFloat, _ cc: CGFloat, _ d: CGFloat) -> CGFloat {
                    0.5 * (2 * b + (-a + cc) * t + (2 * a - 5 * b + 4 * cc - d) * t2 + (-a + 3 * b - 3 * cc + d) * t3)
                }
                out.append(CGPoint(x: c(p[i - 1].x, p[i].x, p[i + 1].x, p[i + 2].x), y: c(p[i - 1].y, p[i].y, p[i + 1].y, p[i + 2].y)))
            }
        }
        out.append(bends[bends.count - 1])
        return out
    }()

    /// The route in a box of `size`.
    public static func path(in size: CGSize) -> Path {
        var p = Path()
        p.addLines(curve.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) })
        return p
    }

    /// `n` stations spread evenly along the route in a box of `size` (the last on the summit), with the fraction of
    /// the route's length each one sits at.
    public static func stations(_ n: Int, in size: CGSize) -> [(point: CGPoint, at: CGFloat)] {
        guard n > 0 else { return [] }
        let pts = curve.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) }
        let lengths = zip(pts, pts.dropFirst()).map { hypot($1.x - $0.x, $1.y - $0.y) }
        let total = lengths.reduce(0, +)
        func point(_ f: CGFloat) -> CGPoint {
            var left = f * total
            for (i, l) in lengths.enumerated() {
                if left <= l, l > 0 {
                    let t = left / l
                    return CGPoint(x: pts[i].x + (pts[i + 1].x - pts[i].x) * t, y: pts[i].y + (pts[i + 1].y - pts[i].y) * t)
                }
                left -= l
            }
            return pts[pts.count - 1]
        }
        return (0..<n).map { i in
            let f: CGFloat = n == 1 ? 1 : CGFloat(i) / CGFloat(n - 1)
            return (point(f), f)
        }
    }
}
