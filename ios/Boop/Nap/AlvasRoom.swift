import SwiftUI
import BoopCore
import BoopDesign

/// The Alvás room in the new look (S6 `mezo-r36n9.288.10`, spec §11): back and info, the lit violet head with the
/// sleep score's ring, the headline and Boop's sentence, then Ma · Hét · Előzmények. The same data and actions as
/// `AreaRoom`'s Alvás branch (night card → „Az éjszaka részletei", the three numbers, the hypnogram, the area's icon
/// buttons, the week of deep sleep, what affected it, the days behind it, tonight's short path with the bedtime
/// reminder's switch, ask Boop). The other `AreaRoom` hues are hidden areas and keep the old page.
struct AlvasRoom: View {
    let brief: Brief
    let ctx: MaiContext
    let onLink: (Brief.Link) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.closeRoom) private var closeRoom
    @Environment(\.openDestination) private var openDestination
    @State private var selected = "Ma"
    @State private var info = false

    private static let hue = VK.alvas2

    /// The shared door (row 24b, `mezo-r36n9.421.16`): with the „Új kinézet" switch on every entry of the room (the
    /// Test page's card, a habit, the chat, an old page's drill) lands on the Porcelán page; off, the room is unchanged.
    var body: some View {
        PAlvasPage(brief: brief, ctx: ctx, onLink: onLink, onBack: back)
    }

    private func back() { if let closeRoom { closeRoom() } else { dismiss() } }

}
