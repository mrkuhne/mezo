import SwiftUI
import BoopCore
import BoopDesign

// What the Graphite pages share in the app (mezo-r36n9.419).

/// The body-figure choice: which drawing stands for the human body. „A profilom szerint" follows the profile's own
/// field where it is set (never a name, a photo or behaviour); anything unclear is the neutral drawing. The choice
/// only picks a picture — it never touches a calculation, a reference value or what the server gets.
struct GRBodyChoiceMenu: View {
    @AppStorage(GRBodyChoice.storageKey) private var raw = GRBodyChoice.auto.rawValue

    private var current: GRBodyChoice { GRBodyChoice(rawValue: raw) ?? .auto }

    var body: some View {
        Menu {
            Picker("Alakrajz", selection: $raw) {
                ForEach(GRBodyChoice.allCases) { Text($0.label).tag($0.rawValue) }
            }
        } label: {
            GRCapsuleLabel("Alakrajz", kind: .quiet, size: .small, icon: "figure.stand", arrow: "chevron.down", tone: GR.ink)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Alakrajz: \(current.label)")
        .accessibilityHint("Kiválasztod, melyik rajz jelenítse meg a testet")
    }
}

/// The body drawing the pages show now: the stored choice against the profile.
struct GRBodyReader {
    static func variant(raw: String, profile: TDProfile?) -> GRBodyVariant {
        GRBodyChoice.resolve(GRBodyChoice(rawValue: raw) ?? .auto, profileSex: profile?.sex)
    }
}
