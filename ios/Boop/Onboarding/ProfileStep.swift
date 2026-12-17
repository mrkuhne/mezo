import SwiftUI
import BoopCore
import BoopDesign

struct ProfileStep: View {
    let model: OnboardingModel
    let name: String
    /// The choice at once, before it is saved: the pictures of the next steps follow it.
    var onSex: (String) -> Void = { _ in }
    @State private var sex: String?
    @State private var height = 178.0
    @State private var birth = Calendar.current.date(from: DateComponents(year: 1990, month: 1, day: 1)) ?? Date()
    @State private var busy = false
    @State private var missingSex = false

    var body: some View {
        VKFlowFrame(tone: .ma, crumb: "Első lépések · Rólad", eyebrow: "Szia, \(name)", title: "Pár adat rólad",
                    sub: "Ebből számolom a keretedet.", onBack: nil, scene: sex == nil ? "udvozles" : "profil") {
            if let p = model.problem { problemCard(onboardingText(p)) }
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Nem").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    HStack(spacing: 8) { choice("Férfi", "M"); choice("Nő", "F") }
                    if missingSex {
                        Text("Válaszd ki az egyiket.").font(.footnote).foregroundStyle(VK.worse)
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Magasság").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(Int(height))").font(.system(size: 52, weight: .semibold, design: .rounded)).monospacedDigit().contentTransition(.numericText(value: height))
                        Text("centi").font(.body).foregroundStyle(VK.ink2)
                    }
                    .foregroundStyle(VK.ink)
                    .accessibilityElement(children: .combine)
                    RulerDial(value: $height, step: 1, range: 50...260, major: 10) { "\(Int($0))" }
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Születési dátum").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    DatePicker("Születési dátum", selection: $birth, in: ...Date(), displayedComponents: .date)
                        .datePickerStyle(.wheel).labelsHidden()
                        .environment(\.locale, Locale(identifier: "hu_HU"))
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(20).frame(maxWidth: .infinity, alignment: .leading).background { VKCardBackground() }
            VKButton(busy ? "Pillanat…" : "Tovább") { if !busy { save() } }.padding(.top, 6)
        }
    }

    private func choice(_ title: String, _ value: String) -> some View {
        let on = sex == value
        return Button { sex = value; missingSex = false; onSex(value) } label: {
            Text(title).font(.body.weight(.semibold)).frame(maxWidth: .infinity).frame(minHeight: 46)
                .foregroundStyle(on ? VK.ground : VK.ink)
                .background(Capsule().fill(on ? VK.fg : VK.fg.opacity(0.1)))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: on)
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

@MainActor func problemCard(_ text: String) -> some View {
    HStack(alignment: .top, spacing: 10) {
        Image(systemName: "exclamationmark.circle.fill").font(.body).foregroundStyle(VK.worse).accessibilityHidden(true)
        Text(text).font(.subheadline.weight(.medium)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
    }
    .padding(14).frame(maxWidth: .infinity, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(VK.worse.opacity(0.12)))
    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(VK.worse.opacity(0.6), lineWidth: 1))
    .accessibilityElement(children: .combine)
}
