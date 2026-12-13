import SwiftUI
import BoopCore
import BoopDesign

// Temporary hosts: each main page first runs in the new shell as it is, then gets its own Pára composition.

struct ParaMaPage: View {
    let onScore: (ScoreKind) -> Void
    let onTab: (VKTab) -> Void
    let onPlace: (PRTab) -> Void
    let onRoom: (RoomEntry) -> Void
    let onChat: () -> Void
    var onHeti: () -> Void = {}
    var onHeted: () -> Void = {}
    var body: some View {
        MaPage(onScore: onScore, onTab: onTab, onRoom: onRoom, onChat: onChat, onHeti: onHeti, onHeted: onHeted)
            .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 70) }
    }
}

struct ParaEtelTab: View {
    var body: some View {
        KajaRoot(onClose: {}, start: nil)
            .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 70) }
    }
}

struct ParaNaploPage: View {
    let onTab: (VKTab) -> Void
    var onHeted: () -> Void = {}
    var body: some View {
        NaploPage(onTab: onTab, onHeted: onHeted)
            .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 70) }
    }
}

struct ParaScorePage: View {
    let kind: ScoreKind
    let onBack: () -> Void
    let onChat: () -> Void
    var body: some View { ScoreDetailPage(kind: kind, onBack: onBack, onChat: onChat) }
}
