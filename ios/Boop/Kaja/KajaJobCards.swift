import SwiftUI
import BoopCore
import BoopDesign

/// The card's headline: the draft's own title once ready, else what he wrote, else what he sent.
func kajaJobTitle(_ card: PendingDraft) -> String {
    if case .ready(let d) = card.state { return draftTitle(d) }
    if let t = card.text, !t.isEmpty { return t }
    return card.hasPhoto ? "Fotó az étkezésről" : "Étkezés"
}

/// The line under the headline, per state.
func kajaJobLine(_ card: PendingDraft, online: Bool) -> String {
    switch card.state {
    case .waiting: online ? "Szólok, ha kész — addig mehetsz tovább." : "Nincs net — a telefonon van, elküldöm, amint lesz."
    case .ready(let d): kajaReadySummary(d)
    case .failed(let why): why
    case .photoWaiting: "Az étkezés elmentve, a fotó feltöltése még hátravan."
    }
}

/// „6 tétel · 512 kcal · egynél nem vagyok biztos".
func kajaReadySummary(_ d: MealDraft) -> String {
    var parts = ["\(d.items.count) tétel", "\(huInt(Int(d.total.kcal.rounded()))) kcal"]
    let unsure = d.items.filter(\.needsReview).count
    if unsure == 1 { parts.append("egynél nem vagyok biztos") } else if unsure > 1 { parts.append("\(unsure) tételnél nem vagyok biztos") }
    return parts.joined(separator: " · ")
}

