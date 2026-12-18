import SwiftUI
import BoopDesign

/// **„Új kinézet"**: the one switch of the Atlas · Porcelán look (owner 2026-12-18, #264). Off = the app as it ships
/// today; on = the new shell and every area that is already rebuilt. The account sheet is the same in both looks, so
/// this one row serves both. The shell follows the stored value by itself (`ShellFace`).
struct UjKinezetCard: View {
    @AppStorage(PCLook.key) private var stored = false

    var body: some View {
        VKGlassCard(padding: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Toggle(isOn: Binding(get: { stored }, set: { PCLook.set($0) })) {
                    Text("Új kinézet").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                }
                .tint(VK.alvas)
                .accessibilityHint("Az Atlas új arculata. Kikapcsolva minden a megszokott.")
                Text(stored ? "Az új arculat látszik. Ami még nincs átépítve, a régi alakjában nyílik."
                            : "Az Atlas készülő új arculata. Bármikor visszakapcsolhatod.")
                    .font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
            }
        }
        .sensoryFeedback(.selection, trigger: stored)
    }
}
