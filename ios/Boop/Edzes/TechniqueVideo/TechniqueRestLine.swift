import SwiftUI
import BoopCore
import BoopDesign

/// „Pihenő 1:24" from the session's rest end, read live, so a skip or +15 s on the Lock Screen shows at once. Never
/// over the player (spec 2026-11-30 §5.5).
struct TechniqueRestLineView: View {
    let ends: @MainActor () -> Date?
    let hue: Hue
    @State private var line = TechniqueRestLine()
    @State private var now = Date()

    var body: some View {
        content
            .task {
                while !Task.isCancelled {
                    now = Date()
                    line.observe(ends: ends(), now: now)
                    try? await Task.sleep(for: .seconds(1))
                }
            }
    }

    @ViewBuilder private var content: some View {
        switch line.display(now: now) {
        case .hidden: EmptyView()
        case .running(let left): row(left)
        case .over: row(0)
        }
    }

    private func row(_ left: Int) -> some View {
        HStack(spacing: 10) {
            PlanMark(.timer, color: hue.glow, size: 20).accessibilityHidden(true)
            if left > 0 {
                let word = Text("Pihenő").nkFont(15, .medium).foregroundStyle(.white).fixedSize()
                let time = Text("\(left / 60):" + String(format: "%02d", left % 60))
                    .nkFont(20, .medium, design: .monospaced).foregroundStyle(.white).fixedSize()
                // One line while it fits; at the largest text the time goes under the word.
                ViewThatFits(in: .horizontal) {
                    HStack { word; Spacer(minLength: 8); time }
                    VStack(alignment: .leading, spacing: 0) { word; time }.frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                Text("Lejárt a pihenő").nkFont(15, .semibold).foregroundStyle(.white)
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 48)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(hue.glow.opacity(left > 0 ? 0.14 : 0.30))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(hue.glow.opacity(0.35))))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(left > 0 ? "Pihenő, \(left / 60) perc \(left % 60) másodperc van hátra" : "Lejárt a pihenő")
    }
}
