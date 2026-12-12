import SwiftUI

/// Boop's face in the chat — „Napszem” (owner pick 2026-12-09, mezo-r36n9.18): a warm sun with two eyes that glance
/// up and aside while Boop is thinking, breathing softly (still under reduced motion). Outside the chat Boop stays the
/// plain `VKBoopDot`.
public struct VKBoopFace: View {
    let size: CGFloat
    let thinking: Bool
    @State private var breathe = false
    @Environment(\.accessibilityReduceMotion) private var still

    public init(size: CGFloat, thinking: Bool = false) {
        self.size = size; self.thinking = thinking
    }

    public var body: some View {
        if VKLook.current.atlas {
            // Living Atlas (mezo-r36n9.415): the open ring and its companion dot. It breathes while it is on screen
            // and shows the same real state the face showed (thinking or not) — never a spinner.
            ATBoopMark(state: thinking ? .gondolkodik : .jelen, color: VK.ink, dot: AT.green)
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        } else { face }
    }
    private var face: some View {
        ZStack {
            Circle().fill(VK.terheles.opacity(0.32)).blur(radius: size * 0.28).frame(width: size * 1.35, height: size * 1.35)
            Circle()
                .fill(RadialGradient(colors: [Color(red: 1, green: 0.93, blue: 0.76), VK.terheles2, VK.terheles],
                                     center: .init(x: 0.32, y: 0.26), startRadius: 1, endRadius: size * 0.8))
                .frame(width: size, height: size)
            HStack(spacing: size * 0.2) {
                Capsule().fill(VK.onHue.opacity(0.85)).frame(width: size * 0.12, height: size * 0.2)
                Capsule().fill(VK.onHue.opacity(0.85)).frame(width: size * 0.12, height: size * 0.2)
            }
            .offset(x: thinking ? size * 0.07 : 0, y: size * 0.02 - (thinking ? size * 0.05 : 0))
            .animation(still ? nil : .easeInOut(duration: 0.35), value: thinking)
        }
        .scaleEffect(breathe ? 1.04 : 1)
        .onAppear {
            guard !still else { return }
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) { breathe = true }
        }
        .accessibilityHidden(true)
    }
}
