import SwiftUI
import BoopCore
import BoopDesign

/// After „Kész a hetem", in Porcelán: composed from the canon's own parts, no new pattern. The scene card leads
/// („siker"), the three dials sit pressed in (Minták · Rólad · Heti tanulás) and fill in turn, what Atlas builds on
/// from now on is a well of rows, and „Bezárom" is the one action. The old screen's falling confetti is left out: the
/// canon moves only the seat and the dials (`kanon.md` §8); the success haptic stays.
struct PAHetedRewardPage: View {
    let summary: AHetedRewardSummary
    let hasHeti: Bool
    let streak: Int
    let onClose: () -> Void
    @State private var show = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PC.groupGap) {
                PCSceneCard(hue: PAHeted.hue, scene: "siker", object: "pc-obj-naplo", fallback: "trophy.fill", height: 210) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Megvan a heted!").font(PCFont.display(30, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                        Text("Köszönöm, ezzel sokat tanultam rólad.").font(PCFont.body).foregroundStyle(PC.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                        if streak > 0 { PAHetedStreak(weeks: streak) }
                    }
                }
                .padding(.top, 12)

                dials

                if !summary.builtOn.isEmpty {
                    VStack(alignment: .leading, spacing: 14) {
                        PCGroupHead("Mostantól erre építek")
                        PCWell(padding: 0, radius: PC.tileRadius) {
                            VStack(spacing: 0) {
                                ForEach(Array(summary.builtOn.enumerated()), id: \.offset) { i, t in
                                    if i > 0 { PCRule(inset: 52) }
                                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                                        PCSymbol("checkmark").font(.subheadline.weight(.bold)).foregroundStyle(PC.better).frame(width: 22)
                                            .accessibilityHidden(true)
                                        Text(t).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                                        Spacer(minLength: 0)
                                    }
                                    .padding(.horizontal, 16).padding(.vertical, 13)
                                }
                            }
                        }
                    }
                }
                if summary.waiting > 0 {
                    Text("\(summary.waiting) kérdés jövő héten visszajön.").font(PCFont.footnote).foregroundStyle(PC.ink3)
                        .frame(maxWidth: .infinity)
                }
                PCPrimaryButton("Bezárom", action: onClose)
            }
            .padding(.horizontal, PC.margin).padding(.top, 8).padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .background { PCGround(lean: PAHeted.tab.lean).ignoresSafeArea() }
        .pcHaptic(.success, trigger: show) { _, now in now }
        .onAppear { withAnimation(reduceMotion ? nil : PCMotion.settle.delay(0.2)) { show = true } }
    }

    private var dials: some View {
        PCWell(padding: 14, radius: PC.tileRadius) {
            let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
                : AnyLayout(HStackLayout(alignment: .top, spacing: 6))
            row {
                if summary.patternsTotal > 0 {
                    dial(summary.patternsAnswered, summary.patternsTotal, .lavender, "Minták",
                         "\(summary.patternsYes) igaz · \(summary.patternsWatch) figyeljük")
                }
                if summary.aboutTotal > 0 {
                    dial(summary.aboutAnswered, summary.aboutTotal, .recovery, "Rólad", "\(summary.aboutKept) megjegyezve")
                }
                if hasHeti { dial(1, 1, .load, "Heti tanulás", "átnézve") }
            }
        }
    }

    private func dial(_ n: Int, _ of: Int, _ hue: PCHue, _ label: String, _ sub: String) -> some View {
        let big = typeSize.isAccessibilitySize
        let stack = big ? AnyLayout(HStackLayout(alignment: .center, spacing: 14)) : AnyLayout(VStackLayout(spacing: 8))
        return stack {
            PCDial(value: show ? Double(n) : 0, max: Double(max(of, 1)), hue: hue, size: big ? 64 : 86, valueText: "\(n)/\(of)",
                   parts: of, accessibilityName: label)
                .environment(\.pcGroove, PC.grooveInWell)
            VStack(alignment: big ? .leading : .center, spacing: 4) {
                Text(label).font(PCFont.tile).foregroundStyle(PC.ink).lineLimit(2)
                Text(sub).font(.caption).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(big ? .leading : .center)
        }
        .frame(maxWidth: .infinity, alignment: big ? .leading : .center)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(of) közül \(n). \(sub)")
    }
}
