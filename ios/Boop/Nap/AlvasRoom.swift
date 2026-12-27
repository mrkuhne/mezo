import SwiftUI
import BoopCore
import BoopDesign

/// The Alvás room: the door to the Porcelán page (`PAlvasPage`), with the brief, the links and the way back. The
/// other `AreaRoom` hues are hidden areas and keep `AreaRoom`.
struct AlvasRoom: View {
    let brief: Brief
    let ctx: MaiContext
    let onLink: (Brief.Link) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.closeRoom) private var closeRoom
    @Environment(\.openDestination) private var openDestination

    /// The shared door (row 24b, `mezo-r36n9.421.16`): every entry of the room (the Test page's card, a habit, the chat,
    /// a drill from another page) lands on the Porcelán page.
    var body: some View {
        PAlvasPage(brief: brief, ctx: ctx, onLink: onLink, onBack: back)
    }

    private func back() { if let closeRoom { closeRoom() } else { dismiss() } }

}
