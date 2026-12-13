import SwiftUI
import BoopCore
import BoopDesign

/// Napló in the Menta look — placeholder until the page is built (same callbacks as `NaploPage`).
struct MentaNaploPage: View {
    let onTab: (VKTab) -> Void
    var onHeted: () -> Void = {}

    var body: some View {
        MTPage(tab: .naplo) {
            MTEmpty(object: "notebook", title: "Napló — készül", text: "Az oldal a Menta arculatban épül.")
                .mtMargin()
        }
    }
}
