import SwiftUI
import BoopCore
import BoopDesign

/// A page pushed onto a tab's stack (mezo-r36n9.358); also the zoom id its card uses.
enum ShellPage: Hashable {
    case room(RoomEntry)
    case score(ScoreKind)
    case chat
    case testadatok(TDLayerStart)
    case aHeted
}

private extension View {
}

