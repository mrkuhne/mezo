import SwiftUI
import BoopCore
import BoopDesign

struct WeightStep: View {
    let model: OnboardingModel
    @State private var kg = 80.0
    @State private var busy = false

    var body: some View {
        VKFlowFrame(tone: .terheles, crumb: "Első lépések · Mérlegelés", eyebrow: "Az első mérés", title: "Mennyi ma?",
                    sub: "Ébredés után, mosdó után a legpontosabb.", onBack: nil, scene: "merleg") {
            if let p = model.problem { problemCard(onboardingText(p)) }
            VStack(spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(hu1(kg)).font(.system(size: 64, weight: .semibold, design: .rounded)).monospacedDigit().contentTransition(.numericText(value: kg))
                    Text("kiló").font(.body).foregroundStyle(VK.ink2)
                }
                .foregroundStyle(VK.ink)
                .accessibilityElement(children: .combine)
                RulerDial(value: $kg, step: 0.1, range: 30...250, major: 10) { "\(Int($0.rounded()))" }
                Text("Húzd oldalra · tizedenként rezeg").font(.footnote).foregroundStyle(VK.ink3)
            }
            .padding(.vertical, 22).padding(.horizontal, 8).frame(maxWidth: .infinity).background { VKCardBackground() }
            VKButton(busy ? "Pillanat…" : "Rögzítem") { if !busy { save() } }.padding(.top, 6)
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
