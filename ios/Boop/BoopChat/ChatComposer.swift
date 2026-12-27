import SwiftUI
import BoopCore
import BoopDesign

/// The answer modes as he reads them.
extension ChatMode {
    var title: String {
        switch self { case .adaptive: "Magától vált"; case .thinking: "Alapos"; case .fast: "Gyors" }
    }
    var line: String {
        switch self {
        case .adaptive: "A kérdéshez igazodik"
        case .thinking: "Tovább gondolkodik, többnek néz utána"
        case .fast: "Rövid, azonnali válasz"
        }
    }
    var symbol: String {
        switch self { case .adaptive: "wand.and.stars"; case .thinking: "brain"; case .fast: "bolt.fill" }
    }
}

