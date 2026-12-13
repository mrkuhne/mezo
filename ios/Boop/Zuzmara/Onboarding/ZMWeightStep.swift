import SwiftUI
import BoopCore
import BoopDesign

/// Step 2, Első súly, in Atlas · Zúzmara: the first weight on a frost ruler with the classic `RulerDial` behaviour
/// (30–250 kg, 0,1 step, a tick per step), the numeral large; the same `OnboardingModel.saveWeight`.
struct ZMWeightStep: View {
    let model: OnboardingModel
    @State private var kg = 80.0
    @State private var busy = false

    var body: some View {
        ZMOnboardingFrame(stage: .suly, eyebrow: "Első lépések · Az első mérés", title: "Mennyi ma?",
                          sub: "Ébredés után, mosdó után a legpontosabb.") {
            if let p = model.problem { ZMOnbProblem(text: onboardingText(p)) }
            ZMTile(.milk, padding: 18) {
                VStack(spacing: 10) {
                    ZMNumeral(hu1(kg), unit: "kiló", size: 76)
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .combine)
                    ZMOnbRuler(value: $kg, step: 0.1, range: 30...250, major: 10, label: { "\(Int($0.rounded()))" },
                               a11yLabel: "Testsúly, kiló")
                    Text("Húzd oldalra · tizedenként rezeg").font(.footnote).zmInk(.tertiary)
                }
                .frame(maxWidth: .infinity)
            }
        } footer: {
            ZMOnbButton(title: busy ? "Pillanat…" : "Rögzítem", busy: busy) { if !busy { save() } }
        }
    }

    private func save() {
        busy = true
        Task {
            defer { busy = false }
            try? await model.saveWeight(kg)
        }
    }
}
