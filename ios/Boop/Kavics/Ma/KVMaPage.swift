import SwiftUI
import BoopCore
import BoopDesign

/// **Ma** in the Kavics look (`mezo-r36n9.435`, spec `docs/superpowers/research/atlas-kavics/01-design-rendszer.md` §6).
/// Placeholder: until the page is built it shows the existing Ma page, so the app always runs.
struct KVMaPage: View {
    let onScore: (ScoreKind) -> Void
    let onTab: (VKTab) -> Void
    let onRoom: (RoomEntry) -> Void
    let onChat: () -> Void
    var onHeti: () -> Void = {}
    var onHeted: () -> Void = {}

    var body: some View {
        MaPage(onScore: onScore, onTab: onTab, onRoom: onRoom, onChat: onChat, onHeti: onHeti, onHeted: onHeted)
    }
}
