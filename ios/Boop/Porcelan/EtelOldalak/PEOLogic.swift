import Foundation
import BoopCore

// The one-line texts of the Porcelán meal and recipe pages' doors (row 14, `mezo-r36n9.421.45`). The cards show
// only their name (owner, 2026-12-22), so these are what VoiceOver says for the state of each; the words come from the data
// the old pages already show, through the same builders (`recipeEatenLine`, `recipeBadges`) — nothing new is worked out.

enum PEO {
    /// „Csirkemell, tortilla lap, saláta és még 2": the first three names, the rest counted. Only the first keeps its
    /// capital, unless a name starts with an acronym („UHT tej").
    static func ingredientLine(_ names: [String]) -> String? {
        let clean = names.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard let first = clean.first else { return nil }
        let rest = clean.dropFirst().map(lowerFirst)
        switch clean.count {
        case 1: return first
        case 2: return "\(first) és \(rest[0])"
        case 3: return "\(first), \(rest[0]) és \(rest[1])"
        default: return "\(first), \(rest[0]), \(rest[1]) és még \(clean.count - 3)"
        }
    }

    private static func lowerFirst(_ s: String) -> String {
        let word = s.split(separator: " ").first.map(String.init) ?? s
        // an acronym or a brand written in capitals keeps its case
        if word.count > 1, word == word.uppercased() { return s }
        return s.prefix(1).lowercased() + s.dropFirst()
    }

    /// „Az 5 recepted közül a 2. legjobb." with both articles right.
    static func rankLine(position: Int, of: Int) -> String {
        "\(hungarianArticle(of)) \(of) recepted közül \(hungarianArticle(position).lowercased()) \(position). legjobb."
    }

    /// „6 lépés, 35 perc" — the „Elkészítés" door.
    static func stepsLine(steps: Int, time: String?) -> String? {
        let parts = [steps > 0 ? "\(steps) lépés" : nil, time].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    /// The marks that ask for his attention in front: an allergen he must avoid or watches, and a processed level over
    /// his rule. A mere notice stays with the ingredients.
    static func attention(_ badges: [DraftBadge]) -> [DraftBadge] {
        badges.filter { $0.tone == .stop || $0.tone == .warn || $0.tone == .processed }
    }

    /// The history head's spoken and written line: how often and when last, or the empty and the failed state. nil
    /// while it loads.
    static func historyLine(_ logs: [RecipeLog]?, problem: Bool, now: Date = Date(), calendar: Calendar = .current) -> String? {
        if problem { return "Most nem látom, mikor etted." }
        guard let logs else { return nil }
        return recipeEatenLine(logs: logs, now: now, calendar: calendar) ?? "Még nem ettél belőle."
    }
}
