import SwiftUI
import BoopCore
import BoopDesign

/// Step 1, Rólad, in Atlas · Zúzmara: the same `OnboardingModel`, validation (a sex must be chosen), ranges and save as
/// the classic `ProfileStep`; sex on a segmented control, height on a labelled frost slider, the birth date on a wheel
/// in a frost well.
struct ZMProfileStep: View {
    let model: OnboardingModel
    let name: String
    @State private var sex: String?
    @State private var height = 178.0
    @State private var birth = Calendar.current.date(from: DateComponents(year: 1990, month: 1, day: 1)) ?? Date()
    @State private var busy = false
    @State private var missingSex = false

    var body: some View {
        ZMOnboardingFrame(stage: .rolad, eyebrow: "Első lépések · Szia, \(name)", title: "Pár adat rólad",
                          sub: "Ebből számolom a keretedet.") {
            if let p = model.problem { ZMOnbProblem(text: onboardingText(p)) }
            ZMTile(.milk, padding: 18) {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 10) {
                        ZMLabel("Nem")
                        ZMOnbSegmented(options: [("Férfi", "M"), ("Nő", "F")], selection: $sex)
                        if missingSex {
                            Text("Válaszd ki az egyiket.").font(.footnote).foregroundStyle(ZM.watch)
                        }
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        ZMLabel("Magasság")
                        ZMNumeral("\(Int(height))", unit: "centi", size: 52)
                            .accessibilityElement(children: .combine)
                        ZMOnbSlider(value: $height, range: 50...260, step: 1, label: "Magasság", unit: "centi",
                                    ends: ("50", "260"))
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        ZMLabel("Születési dátum")
                        DatePicker("Születési dátum", selection: $birth, in: ...Date(), displayedComponents: .date)
                            .datePickerStyle(.wheel).labelsHidden()
                            .environment(\.locale, Locale(identifier: "hu_HU"))
                            .tint(ZM.glacier)
                            .frame(maxWidth: .infinity)
                            .background(RoundedRectangle(cornerRadius: ZM.radiusSmall, style: .continuous).fill(ZM.sunk))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } footer: {
            ZMOnbButton(title: busy ? "Pillanat…" : "Tovább", busy: busy) { if !busy { save() } }
        }
    }

    private func save() {
        guard let sex else { missingSex = true; return }
        busy = true
        Task {
            defer { busy = false }
            try? await model.saveProfile(sex: sex, heightCm: height, birthDate: birth)
        }
    }
}
