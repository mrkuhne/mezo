import SwiftUI

/// Boop's face in the chat — „Napszem” (owner pick 2026-12-09, mezo-r36n9.18): a warm sun with two eyes that glance
/// up and aside while Boop is thinking, breathing softly (still under reduced motion). Outside the chat Boop stays the
/// plain `VKBoopDot`.
public struct VKBoopFace: View {
    let size: CGFloat
    let thinking: Bool

    public init(size: CGFloat, thinking: Bool = false) {
        self.size = size; self.thinking = thinking
    }

    public var body: some View {
        // Rosé: Atlas's coin; the globe turns while Atlas is thinking (no idle breathing loop)
        RZAtlasCoin(size: size, thinking: thinking)
    }
}
