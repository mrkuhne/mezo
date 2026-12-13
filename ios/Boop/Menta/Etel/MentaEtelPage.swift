import SwiftUI
import BoopCore
import BoopDesign

/// Étel in the Menta look — placeholder until the page is built.
struct MentaEtelPage: View {
    var body: some View {
        MTPage(tab: .etel) {
            MTEmpty(object: "basket", title: "Étel — készül", text: "Az oldal a Menta arculatban épül.")
                .mtMargin()
        }
    }
}
