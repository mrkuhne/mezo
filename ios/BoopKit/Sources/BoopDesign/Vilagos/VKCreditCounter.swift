import SwiftUI

/// mezo-r36n9.458 D1 — the header credit counter: coin + number, no word. When credits arrive the number climbs
/// slowly, tenth by tenth, to the new value while the coin glows; it settles after. A drop (spending) or reduced motion
/// is one quiet 0,45 s cross-fade, never a count-down show. Ported from the approved spike (`FCreditCounter`).
public struct VKCreditCounter: View {
    let tenths: Int
    var still: Bool
    let action: () -> Void
    @State private var shown: Int?
    @State private var glow = 0.0
    @State private var rolling: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(tenths: Int, still: Bool = false, action: @escaping () -> Void) {
        self.tenths = tenths
        self.still = still
        self.action = action
    }

    private var calm: Bool { still || reduceMotion }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                VKCreditGlyph(color: VK.ink, size: 17, glow: glow)
                Text(Self.text(shown ?? tenths))
                    .font(.body.weight(.semibold)).monospacedDigit()
                    .contentTransition(calm ? .opacity : .numericText(value: Double(shown ?? tenths)))
                    .foregroundStyle(VK.ink)
                    .shadow(color: .white.opacity(0.5 * glow), radius: 5 * glow)
            }
            .padding(.leading, 12).padding(.trailing, 15)
            .frame(minHeight: 44)
            .glassEffect(.regular.interactive(), in: .capsule)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kredit: \(Self.text(tenths))")
        .accessibilityHint("Megnyitja a Keretemet")
        .accessibilityAddTraits(.isButton)
        .onAppear { if shown == nil { shown = tenths } }
        .onChange(of: tenths) { old, new in roll(from: shown ?? old, to: new) }
        .onDisappear { rolling?.cancel() }
    }

    /// One decimal, Hungarian comma (the same rule as BoopCore's `creditText`).
    static func text(_ tenths: Int) -> String {
        "\(tenths < 0 ? "−" : "")\(abs(tenths) / 10),\(abs(tenths) % 10)"
    }

    private func roll(from: Int, to: Int) {
        rolling?.cancel()
        if calm || to < from {
            withAnimation(.easeInOut(duration: 0.45)) { shown = to }
            return
        }
        let steps = to - from
        // slow on purpose: ~0,2 s a tenth for a small gain, the whole climb never longer than ~3 s
        let interval = min(0.22, max(0.07, 3.0 / Double(steps)))
        rolling = Task { @MainActor in
            withAnimation(.easeOut(duration: 0.5)) { glow = 1 }
            var v = from
            while v < to {
                try? await Task.sleep(for: .seconds(interval))
                if Task.isCancelled { return }
                v += 1
                withAnimation(.smooth(duration: interval * 0.95)) { shown = v }
            }
            try? await Task.sleep(for: .seconds(0.35))
            withAnimation(.easeInOut(duration: 1.1)) { glow = 0 }
        }
    }
}
