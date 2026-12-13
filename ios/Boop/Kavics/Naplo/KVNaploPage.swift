import SwiftUI
import BoopCore
import BoopDesign

/// **Napló** in the Kavics look (`mezo-r36n9.435`, spec `docs/superpowers/research/atlas-kavics/01-design-rendszer.md` §6).
/// Placeholder: until the page is built it shows the existing Napló page, so the app always runs.
struct KVNaploPage: View {
    let onTab: (VKTab) -> Void
    var onHeted: () -> Void = {}

    var body: some View { NaploPage(onTab: onTab, onHeted: onHeted) }
}
