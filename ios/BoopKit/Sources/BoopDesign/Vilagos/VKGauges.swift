import SwiftUI

/// How many ticks of `count` light up for a fraction (clamped 0…1).
public func vkTicksOn(count: Int, fraction: Double) -> Int {
    Int((Double(count) * min(max(fraction, 0), 1)).rounded(.down))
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

