import SwiftUI
import BoopCore
import BoopDesign

/// Placeholder until the Horizont Ma page lands: the existing Ma page.
struct HZMaHost: View {
    let onScore: (ScoreKind) -> Void
    let onTab: (VKTab) -> Void
    let onRoom: (RoomEntry) -> Void
    let onChat: () -> Void
    let onHeti: () -> Void
    let onHeted: () -> Void
    let onEtel: () -> Void
    var body: some View {
        MaPage(onScore: onScore, onTab: onTab, onRoom: onRoom, onChat: onChat, onHeti: onHeti, onHeted: onHeted)
    }
}

/// Placeholder until the Horizont score page lands.
struct HZScoreDetailPage: View {
    let kind: ScoreKind
    let onBack: () -> Void
    let onChat: () -> Void
    var body: some View { ScoreDetailPage(kind: kind, onBack: onBack, onChat: onChat) }
}
