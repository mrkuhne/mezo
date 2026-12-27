import SwiftUI

/// Boop's face in the new look: a small amber orb with a soft glow.
public struct VKBoopDot: View {
    var size: CGFloat
    public init(size: CGFloat = 28) { self.size = size }
    public var body: some View {
        ZStack {
            Circle().fill(VK.terheles.opacity(0.35)).blur(radius: size * 0.25).frame(width: size * 1.3, height: size * 1.3)
            Circle()
                .fill(RadialGradient(colors: [Color(red: 1, green: 0.93, blue: 0.76), VK.terheles2, VK.terheles],
                                     center: .init(x: 0.32, y: 0.28), startRadius: 1, endRadius: size * 0.75))
                .frame(width: size, height: size)
        }
        .accessibilityHidden(true)
    }
}

