import SwiftUI

/// How many ticks of `count` light up for a fraction (clamped 0…1).
public func vkTicksOn(count: Int, fraction: Double) -> Int {
    Int((Double(count) * min(max(fraction, 0), 1)).rounded(.down))
}

/// How many dots of a cols × rows matrix fill for a fraction (clamped 0…1).
public func vkDotsOn(cols: Int, rows: Int, fraction: Double) -> Int {
    Int((Double(cols * rows) * min(max(fraction, 0), 1)).rounded())
}

/// Steps as a tick bar: lit ticks glow in the hue.
public struct VKTickBar: View {
    let fraction: Double
    let hue: Color
    var count: Int
    public init(fraction: Double, hue: Color, count: Int = 44) { self.fraction = fraction; self.hue = hue; self.count = count }
    public var body: some View {
        let on = vkTicksOn(count: count, fraction: fraction)
        HStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { i in
                Capsule().fill(i < on ? hue : VK.track)
                    .frame(width: 2.6)
                    .frame(maxWidth: .infinity)
                    .shadow(color: i < on ? hue.opacity(0.8) : .clear, radius: 3)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The Egészségfigyelő's dial: 40 ticks round, green where normal, the count in the middle.
public struct VKTickDial: View {
    let fraction: Double
    let center: String
    let sub: String
    var size: CGFloat
    public init(fraction: Double, center: String, sub: String, size: CGFloat = 92) {
        self.fraction = fraction; self.center = center; self.sub = sub; self.size = size
    }
    public var body: some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [.white.opacity(0.07), .white.opacity(0)],
                                         center: .init(x: 0.35, y: 0.25), startRadius: 2, endRadius: size * 0.7))
            ForEach(0..<40, id: \.self) { i in
                let a = Double(i) / 40
                Capsule()
                    .fill(a < fraction ? Color(hue: 0.40 - a * 0.06, saturation: 0.62, brightness: 0.85) : VK.track)
                    .frame(width: 2, height: 7)
                    .offset(y: -size * 0.38)
                    .rotationEffect(.degrees(a * 360))
            }
            VStack(spacing: 0) {
                Text(center).font(.system(size: size * 0.22, weight: .semibold, design: .rounded)).foregroundStyle(VK.ink)
                Text(sub).font(.system(size: size * 0.11, weight: .medium)).foregroundStyle(VK.ink3)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// A macro as a dot matrix: filled dots = the eaten share of the target.
public struct VKDots: View {
    let fraction: Double
    let hue: Color
    var cols: Int
    var rows: Int
    public init(fraction: Double, hue: Color, cols: Int = 7, rows: Int = 3) {
        self.fraction = fraction; self.hue = hue; self.cols = cols; self.rows = rows
    }
    public var body: some View {
        let on = vkDotsOn(cols: cols, rows: rows, fraction: fraction)
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            ForEach(0..<rows, id: \.self) { r in
                GridRow {
                    ForEach(0..<cols, id: \.self) { c in
                        Circle().fill(r * cols + c < on ? hue : hue.opacity(0.18)).frame(width: 7, height: 7)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}
