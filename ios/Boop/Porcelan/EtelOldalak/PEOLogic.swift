import Foundation
import BoopCore

// The one-line texts of the Porcelán meal and recipe pages' doors (row 14, `mezo-r36n9.421.45`). Every card in front
// tells the state of its thing by itself in one plain sentence (`elso-valtozat.md` §2); the words come from the data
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

    /// The name of a score's dimension as the subject of a sentence, with its article.
    static func dimensionPhrase(_ id: String) -> String {
        switch id {
        case "macro": "a makrók aránya"
        case "nova": "a feldolgozottság"
        case "who": "a WHO-ajánlás"
        case "micro": "a rost"
        case "fat_quality": "a zsírminőség"
        case "plant_diversity": "a növényi változatosság"
        case "energy_density": "az energiasűrűség"
        case "context": "a napi helyzet"
        case "portion": "az adag mérete"
        default: "ez a szempont"
        }
    }

    /// „Legerősebb pontja a makrók aránya, leggyengébb a rost." — the „Miért ennyi?" door. With no extremes it counts
    /// the dimensions that were scored; with none, nil (the door then says nothing it does not know).
    static func dimensionLine(_ entries: [DimensionEntry], weakest: String?, strongest: String?) -> String? {
        switch (strongest, weakest) {
        case let (s?, w?): return "Legerősebb pontja \(dimensionPhrase(s)), leggyengébb \(dimensionPhrase(w))."
        case let (s?, nil): return "Legerősebb pontja \(dimensionPhrase(s))."
        case let (nil, w?): return "Leggyengébb pontja \(dimensionPhrase(w))."
        case (nil, nil):
            let scored = entries.filter { $0.points != nil }.count
            return scored == 0 ? nil : "\(scored) szempont szerint értékeltem."
        }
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
