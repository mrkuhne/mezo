import SwiftUI
import BoopCore
import BoopDesign

// Jelöltek (spike screen 3): the server's 1–3 flawless split candidates, the recommended one first, each with its week
// of session minutes against his limit and the reasons in his words; when nothing fits, the 3b content
// (`UjBlokkNemFer`). „Ezzel kezdem" generates, saves and starts the chosen one.

struct UjBlokkCandidateCard: View {
    let candidate: WireCandidate
    let limit: Int
    let selected: Bool
    let select: () -> Void

    private var over: Bool { candidate.longest > limit }

    var body: some View {
        Button(action: select) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 5) {
                        if candidate.recommended {
                            Text("Ajánlott").font(.caption.weight(.semibold))
                                .foregroundStyle(VK.onHue)
                                .padding(.horizontal, 9).padding(.vertical, 3)
                                .background(Capsule().fill(PlanInk.accent))
                        } else if over {
                            Text("Túllépi a \(limit) percet").font(.caption.weight(.semibold))
                                .foregroundStyle(PlanInk.warn)
                                .padding(.horizontal, 9).padding(.vertical, 3)
                                .background(Capsule().fill(PlanInk.warn.opacity(0.16)))
                        }
                        Text(candidate.splitLabel).font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        if let line = candidate.dayLine {
                            Text(line).font(.footnote).foregroundStyle(VK.ink3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 6)
                    VStack(alignment: .trailing, spacing: 0) {
                        Text("~\(candidate.longest)").font(.system(.title, design: .rounded).weight(.semibold).monospacedDigit())
                            .foregroundStyle(over ? PlanInk.warn : VK.ink)
                        Text("perc").font(.caption).foregroundStyle(VK.ink3)
                    }
                    selectMark
                }
                UjBlokkDayBars(minutes: UjBlokkDayBars.minutes(candidate.evaluation), limit: limit)
                let lines = candidate.reasons.compactMap { planReasonLine($0, target: limit) }
                if !lines.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(Array(lines.enumerated()), id: \.offset) { _, l in UjBlokkWhyLine(tone: l.tone, text: l.text) }
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { VKGlass() }
            .overlay(RoundedRectangle(cornerRadius: VK.cardRadius, style: .continuous).strokeBorder(VK.fg.opacity(selected ? 0.85 : 0), lineWidth: 1.5))
            .contentShape(RoundedRectangle(cornerRadius: VK.cardRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var selectMark: some View {
        ZStack {
            Circle().stroke(VK.fg.opacity(selected ? 0 : 0.35), lineWidth: 1.5)
            if selected {
                Circle().fill(VK.fg)
                PlanMark(.check, color: VK.ground, size: 13)
            }
        }
        .frame(width: 24, height: 24)
    }
}
