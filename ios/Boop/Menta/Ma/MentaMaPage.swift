import SwiftUI
import BoopCore
import BoopDesign

/// Ma in the Menta look — placeholder until the page is built (same callbacks as `MaPage`).
struct MentaMaPage: View {
    let onScore: (ScoreKind) -> Void
    let onTab: (VKTab) -> Void
    let onRoom: (RoomEntry) -> Void
    let onChat: () -> Void
    var onHeti: () -> Void = {}
    var onHeted: () -> Void = {}

    var body: some View {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "mentaKit") { MentaKitGallery() } else { placeholder }
        #else
        placeholder
        #endif
    }

    private var placeholder: some View {
        MTPage(tab: .ma) {
            MTEmpty(object: "mint", title: "Ma — készül", text: "Az oldal a Menta arculatban épül.")
                .mtMargin()
        }
    }
}

/// One of the three daily scores on its own page — placeholder until the page is built.
struct MentaScorePage: View {
    let kind: ScoreKind
    let onBack: () -> Void
    let onChat: () -> Void

    var body: some View {
        ScoreDetailPage(kind: kind, onBack: onBack, onChat: onChat).vkPage()
    }
}
