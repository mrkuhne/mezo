import SwiftUI
import BoopCore
import BoopDesign

// The weekly review (mezo-r36n9.83) — the approved spike's deck on Monday's real proposal: one card per muscle that
// changes, one tile per exercise change with its own accept / keep, a "nem változik" card, a summary card that sends
// everything at once (the undecided lines stay as they were). A proposal that already took effect opens read-only.

struct WeekReviewDeck: View {
    @State var model: WeekReviewModel
    let onClose: () -> Void
    /// DEBUG review: `-previewBlokkCard N` opens the deck on card N.
    @State var index = UserDefaults.standard.integer(forKey: "previewBlokkCard")
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    @ViewBuilder private var face: some View {
        porcelainFace
    }

    var body: some View {
        face
        .task { if model.phase == .loading, model.review == nil { await model.load() } }
        .vkScheme()
    }

}

/// The Monday–Sunday of the week a proposal was made for, „NOV. 30 – DEC. 6.".
func reviewWeekRange(_ createdAt: String) -> String? {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    let date = f.date(from: createdAt) ?? ISO8601DateFormatter().date(from: createdAt)
    guard let date else { return nil }
    var cal = Calendar(identifier: .gregorian)
    cal.firstWeekday = 2
    cal.timeZone = .current
    guard let monday = cal.dateInterval(of: .weekOfYear, for: date)?.start,
          let sunday = cal.date(byAdding: .day, value: 6, to: monday) else { return nil }
    let months = ["JAN.", "FEB.", "MÁRC.", "ÁPR.", "MÁJ.", "JÚN.", "JÚL.", "AUG.", "SZEPT.", "OKT.", "NOV.", "DEC."]
    let a = cal.dateComponents([.month, .day], from: monday), b = cal.dateComponents([.month, .day], from: sunday)
    let left = "\(months[(a.month ?? 1) - 1]) \(a.day ?? 1)."
    let right = a.month == b.month ? "\(b.day ?? 1)." : "\(months[(b.month ?? 1) - 1]) \(b.day ?? 1)."
    return "\(left) – \(right)"
}

// MARK: - The entrance on the Blokk tab

/// The zoom sources: the builder grows out of its button, the deck out of the week's card (owner, 2026-11-19 —
/// not slid up from the bottom; a full page zooms out of what was tapped, like the home ring's orbs).
enum PlanZoom: String { case builder, review }

/// The card on Edzés → Mezociklus: the week waiting for approval (Átnézem / Elfogadom átnézés nélkül) and what took
/// effect. Shows nothing when there is no proposal. The way into the builder is the mezociklus card's Szerkesztés
/// (mezo-r36n9.177).
struct WeekReviewEntrance: View {
    let model: WeekReviewModel
    let hue: Hue
    let openReview: @MainActor @Sendable () -> Void
    @State var accepting = false

    var body: some View {
        porcelainFace
    }

    /// „Egy-egy sorozattal több a hátra, két gyakorlatnál nő a súly."
    func summary(_ review: WeekReview) -> String {
        let sets = review.lines.filter { if case .sets = $0.kind { true } else { false } }.count
        let weight = review.lines.filter { if case .weight = $0.kind { true } else { false } }.count
        let reps = review.lines.filter { if case .reps = $0.kind { true } else { false } }.count
        var parts: [String] = []
        if sets > 0 { parts.append("\(sets) sorozatváltozás") }
        if weight > 0 { parts.append("\(weight) gyakorlatnál nő a súly") }
        if reps > 0 { parts.append("\(reps) ismétlésváltozás") }
        return parts.isEmpty ? "" : parts.joined(separator: ", ").prefix(1).uppercased() + parts.joined(separator: ", ").dropFirst() + "."
    }
}

