#if DEBUG
import SwiftUI
import BoopDesign

/// Living Atlas prototype (mezo-r36n9.415): a small floating handle on the trailing edge that switches the look
/// (Eredeti / Living Atlas) and the light / dark choice while the app runs. Debug builds only; `-lookSwitch NO` hides it
/// for clean screenshots.
struct LookSwitcher: View {
    @AppStorage(VKLook.storageKey) private var lookRaw = VKLook.eredeti.rawValue
    @AppStorage(VKAppearance.storageKey) private var appearanceRaw = VKAppearance.fallback.rawValue
    @AppStorage("boop.lookSwitch") private var shown = true
    /// The layout exploration (mezo-r36n9.415): Ma's composition, only in the illustrated look.
    @AppStorage(MaLayout.storageKey) private var layoutRaw = MaLayout.standard.rawValue

    var body: some View {
        if shown {
            let look = VKLook.parse(lookRaw) ?? .eredeti
            Menu {
                Section("Megjelenés") {
                    Picker("Megjelenés", selection: $lookRaw) {
                        ForEach(VKLook.allCases) { Text($0.label).tag($0.rawValue) }
                    }
                }
                if look.rich {
                    Section("Ma elrendezése") {
                        Picker("Elrendezés", selection: $layoutRaw) {
                            ForEach(MaLayout.allCases) { Text($0.label).tag($0.rawValue) }
                        }
                    }
                }
                Section("Világos / sötét") {
                    Picker("Kinézet", selection: $appearanceRaw) {
                        ForEach(VKAppearance.allCases) { Text($0.label).tag($0.rawValue) }
                    }
                }
            } label: {
                Text(look.short + (look.rich ? (MaLayout.parse(layoutRaw) ?? .standard).short : ""))
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 9).frame(height: 30)
                    .background(Color(red: 0.08, green: 0.29, blue: 0.31).opacity(0.92), in: Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 1))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Megjelenés váltása, most: \(look.label)")
            .padding(.trailing, 2)
        }
    }
}
#endif
