import SwiftUI
import BoopCore
import BoopDesign

// Temporary host until the Zúzmara page is built (mezo-r36n9.439): forwards to the page it replaces.

struct ZMMaPage: View {
    let onScore: (ScoreKind) -> Void
    let onTab: (VKTab) -> Void
    let onRoom: (RoomEntry) -> Void
    let onChat: () -> Void
    var onHeti: () -> Void = {}
    var onHeted: () -> Void = {}
    var body: some View { MaPage(onScore: onScore, onTab: onTab, onRoom: onRoom, onChat: onChat, onHeti: onHeti, onHeted: onHeted) }
}
