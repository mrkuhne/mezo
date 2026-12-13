import SwiftUI
import BoopCore
import BoopDesign

// The hosts of the pages that keep their own logic: Ma and Napló wear their Pára face, Étel is the food root as a place.

struct ParaMaPage: View {
    let onScore: (ScoreKind) -> Void
    let onTab: (VKTab) -> Void
    let onPlace: (PRTab) -> Void
    let onRoom: (RoomEntry) -> Void
    let onChat: () -> Void
    var onHeti: () -> Void = {}
    var onHeted: () -> Void = {}
    var body: some View {
        MaPage(onScore: onScore, onTab: onTab, onRoom: onRoom, onChat: onChat, onHeti: onHeti, onHeted: onHeted, para: true)
    }
}

/// The Étel place: the food root as a main page (its stores, sheets and pushed pages unchanged).
struct ParaEtelTab: View {
    var start: KajaRoot.Week? = nil
    var body: some View { KajaRoot(onClose: {}, start: start, tabRoot: true) }
}

struct ParaNaploPage: View {
    let onTab: (VKTab) -> Void
    var onHeted: () -> Void = {}
    var body: some View {
        NaploPage(onTab: onTab, onHeted: onHeted, para: true)
    }
}
