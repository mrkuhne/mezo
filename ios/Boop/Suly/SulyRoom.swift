import SwiftUI
import BoopCore
import BoopDesign

/// The Súly room (`mezo-r36n9.158`, owner 2026-11-24; S6 `mezo-r36n9.288.10`): the door to `PTestWeightPage`.
/// Data: `SulyStore` — the season, the trend, the weigh-ins, the body samples.
struct SulyRoom: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.closeRoom) private var closeRoom
    @Environment(\.openDestination) private var openDestination
    @Environment(\.openPick) private var openPick
    @SceneStorage("suly.tab") private var selected: String = "Ma"

    init() {
        #if DEBUG
        // Simulator review: `-sulyTab Test|Napló` opens the room on that tab.
        let preview = UserDefaults.standard.string(forKey: "sulyTab")
        _selected = SceneStorage(wrappedValue: preview ?? "Ma", "suly.tab")
        #endif
    }

    /// The shared door (row 24, `mezo-r36n9.421.16`): every entry that reaches this room (a drill from another page, a
    /// habit, a notification) lands on the Porcelán page.
    var body: some View {
        PTestWeightPage(onBack: { if let closeRoom { closeRoom() } else { dismiss() } })
    }

}
