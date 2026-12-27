import SwiftUI
import BoopCore
import BoopDesign

/// The Súly room (`mezo-r36n9.158`, owner 2026-11-24; new look S6 `mezo-r36n9.288.10`): a lit gold head whose ring
/// carries the pace score (how well the weight follows the season's plan), Ma · Test · Napló under it. Data: `SulyStore` — the season, the trend, the weigh-ins, the body samples.
struct SulyRoom: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.closeRoom) private var closeRoom
    @Environment(\.openDestination) private var openDestination
    @Environment(\.openPick) private var openPick
    @Environment(SulyStore.self) private var store: SulyStore?
    @SceneStorage("suly.tab") private var selected: String = "Ma"
    @State private var toast: String?
    @State private var info: SulyInfo?

    init() {
        #if DEBUG
        // Simulator review: `-sulyTab Test|Napló` opens the room on that tab.
        let preview = UserDefaults.standard.string(forKey: "sulyTab")
        _selected = SceneStorage(wrappedValue: preview ?? "Ma", "suly.tab")
        #endif
    }

    /// The shared door (row 24, `mezo-r36n9.421.16`): with the „Új kinézet" switch on every entry that reaches this
    /// room (an old page's drill, a habit, a notification) lands on the Porcelán page; off, the room is unchanged.
    var body: some View {
        PTestWeightPage(onBack: { if let closeRoom { closeRoom() } else { dismiss() } })
    }

}
