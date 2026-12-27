import SwiftUI
import BoopCore
import BoopDesign

/// „Melyik napot csinálod ma?" (mezo-r36n9.163, owner 2026-11-25): the week's open training days, the missed ones
/// first. A pick turns the Ma card into that day; „Indítás" then starts it with the usual briefing and player.
struct OtherDaySheet: View {
    let choices: [OtherDayChoice]
    let hue: Hue
    let onPick: (UUID) -> Void
    @Environment(\.dismiss) var dismissSheet

    var body: some View {
        // Átépítés 17: the Porcelán face (`Porcelan/EdzesAloldalak/PEdzesSettings.swift`).
        porcelainFace
    }

}
