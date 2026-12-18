import SwiftUI
import BoopCore
import BoopDesign

/// After „Kész a hetem”: confetti, the streak, the Ma page's three dials (Minták · Rólad · Heti tanulás) and what
/// Boop builds on from now on.
struct AHetedRewardScreen: View {
    let summary: AHetedRewardSummary
    let hasHeti: Bool
    let streak: Int
    let onClose: () -> Void
    @State private var show = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            LinearGradient(colors: [VK.alvas.opacity(0.75), VK.ground, VK.ground], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
                .background(VK.ground.ignoresSafeArea())
            AHetedConfetti().ignoresSafeArea().allowsHitTesting(false)
            ScrollView {
                VStack(spacing: 22) {
                    VStack(spacing: 8) {
                        PCHeadFigure("siker", height: 170, maxWidth: 200, melts: true)
                        Text("Megvan a heted!").font(.system(size: 34, weight: .bold)).foregroundStyle(VK.ink)
                            .accessibilityAddTraits(.isHeader)
                        Text("Köszönöm, ezzel sokat tanultam rólad.").font(.body).foregroundStyle(VK.ink2)
                            .multilineTextAlignment(.center)
                        if streak > 0 { AHetedStreakChip(weeks: streak).padding(.top, 4) }
                    }
                    .padding(.top, 56)
                    .opacity(show ? 1 : 0).offset(y: show ? 0 : 16)

                    HStack(alignment: .top, spacing: 8) {
                        if summary.patternsTotal > 0 {
                            dial(summary.patternsAnswered, summary.patternsTotal, .alvas, "Minták",
                                 "\(summary.patternsYes) igaz · \(summary.patternsWatch) figyeljük", 0)
                        }
                        if summary.aboutTotal > 0 {
                            dial(summary.aboutAnswered, summary.aboutTotal, .regeneracio, "Rólad", "\(summary.aboutKept) megjegyezve", 1)
                        }
                        if hasHeti { dial(1, 1, .terheles, "Heti tanulás", "átnézve", 2) }
                    }
                    .padding(.top, 6)

                    if !summary.builtOn.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            VKEyebrow("Mostantól erre építek", VK.regen2)
                            ForEach(Array(summary.builtOn.enumerated()), id: \.offset) { _, t in
                                HStack(alignment: .top, spacing: 10) {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(VK.better).accessibilityHidden(true)
                                    Text(t).font(.subheadline.weight(.medium)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 0)
                                }
                            }
                        }
                        .padding(18).frame(maxWidth: .infinity, alignment: .leading).background { VKGlass() }
                        .opacity(show ? 1 : 0)
                    }
                    if summary.waiting > 0 {
                        Text("\(summary.waiting) kérdés jövő héten visszajön.").font(.footnote).foregroundStyle(VK.ink3)
                    }
                    VKButton("Bezárom", action: onClose).padding(.top, 6)
                }
                .padding(.horizontal, 20).padding(.bottom, 40)
            }
        }
        .sensoryFeedback(.success, trigger: show)
        .onAppear { withAnimation(reduceMotion ? .easeIn(duration: 0.2) : .spring(duration: 0.7).delay(0.15)) { show = true } }
    }

    private func dial(_ n: Int, _ of: Int, _ hue: VKHue, _ label: String, _ sub: String, _ i: Int) -> some View {
        VStack(spacing: 8) {
            VKDialRing(value: show ? Double(n) : 0, max: Double(max(of, 1)), word: nil, hue: hue, size: 100,
                       endLabels: false, valueText: "\(n)/\(of)", accessibilityName: label)
                .animation(reduceMotion ? nil : .spring(duration: 1.0, bounce: 0.25).delay(0.3 + Double(i) * 0.15), value: show)
            Text(label).font(.headline).foregroundStyle(VK.ink).lineLimit(2).multilineTextAlignment(.center)
            Text(sub).font(.caption).foregroundStyle(VK.ink2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
