import SwiftUI
import BoopCore
import BoopDesign

/// The two small cards under the home's hero open one of these (spec 2026-12-08 §7.1): what the card's number is made
/// of. Only what the list carries is shown — nothing is guessed (records and per-week sessions are not in it; the
/// closed run's report holds them).
enum MezoStat: String, Identifiable {
    case rekord, eddig, szunet, hatra, indul, hossz
    var id: String { rawValue }
}

struct MezoStatSheet: View {
    let kind: MezoStat
    let card: MezoCard
    let today: Date
    /// The planned run waiting behind a paused one.
    let waiting: MezoCard?
    private let hue = VKHue.terheles

    @Environment(\.dismiss) var dismiss

    var body: some View {
        porcelainFace
    }

    var week: Int { max(1, card.kind == .paused ? (card.pausedWeek ?? card.currentWeek) : card.currentWeek) }

}
