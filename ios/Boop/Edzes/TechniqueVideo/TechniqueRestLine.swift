import SwiftUI
import BoopCore
import BoopDesign

/// The rest line's clock: the sheet feeds it once a second, and only the line reads it.
@MainActor @Observable
final class TechniqueRestClock {
    private(set) var display: TechniqueRestLine.Display = .hidden
    @ObservationIgnored private var line = TechniqueRestLine()
    func tick(ends: Date?, now: Date) {
        line.observe(ends: ends, now: now)
        let d = line.display(now: now)
        if d != display { display = d }
    }
}

struct TechniqueRestLineBox: View {
    let clock: TechniqueRestClock
    let hue: Hue
    var body: some View {
        switch clock.display {
        case .hidden: EmptyView()
        case .running(let left): TechniqueRestLineView(left: left, hue: hue)
        case .over: TechniqueRestLineView(left: 0, hue: hue)
        }
    }
}

/// „Pihenő 1:24" or „Lejárt a pihenő" (spec 2026-11-30 §5.5). The sheet owns the clock and the `TechniqueRestLine`
/// state; this only draws a line that is not hidden. Never over the player.
struct TechniqueRestLineView: View {
    let left: Int
    let hue: Hue

    var body: some View { row(left) }

    private func row(_ left: Int) -> some View {
        HStack(spacing: 10) {
            PlanMark(.timer, color: VK.terheles, size: 20).accessibilityHidden(true)
            if left > 0 {
                let word = Text("Pihenő").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink).fixedSize()
                let time = Text("\(left / 60):" + String(format: "%02d", left % 60))
                    .font(.system(.title3, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink).fixedSize()
                // One line while it fits; at the largest text the time goes under the word.
                ViewThatFits(in: .horizontal) {
                    HStack { word; Spacer(minLength: 8); time }
                    VStack(alignment: .leading, spacing: 0) { word; time }.frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                Text("Lejárt a pihenő").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 48)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(VK.terheles.opacity(left > 0 ? 0.14 : 0.30))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(VK.terheles.opacity(0.35))))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(left > 0 ? "Pihenő, \(left / 60) perc \(left % 60) másodperc van hátra" : "Lejárt a pihenő")
    }
}
