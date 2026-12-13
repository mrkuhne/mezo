import SwiftUI
import BoopCore
import BoopDesign

/// The Edzés tab's face in the Menta look — placeholder until it is built. A drop-in for `EdzesFulView`: the same
/// model and the same actions, so `EdzesRoom` keeps the store, the player and every cover.
struct MentaEdzesFace: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions

    var body: some View {
        MTPage(tab: .edzes, allowsFuture: true) {
            MTEmpty(object: "dumbbell", title: "Edzés — készül", text: "Az oldal a Menta arculatban épül.")
                .mtMargin()
        }
    }
}
