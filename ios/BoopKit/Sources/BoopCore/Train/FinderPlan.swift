import Foundation

// The planner side of the shared finder (mezo-r36n9.372, plan Task 6): the chips ↔ the server's muscle tokens, the
// server's suggestions as finder cards, and the add mode's picks back as catalogue rows with their prescriptions.

extension FinderFilters {
    /// Opens on the fine tokens a caller already chose (a muscle card's „add for this muscle").
    public init(muscles: Set<String>) {
        let tokens = Set(muscles.map { $0.lowercased() })
        self.init(groups: Set(tokens.map(FinderItem.group(of:))),
                  parts: tokens.filter { t in SubMuscles.groups.contains { $0.parts.contains { $0.id == t } && $0.parts.count > 1 } })
    }
}

/// The fine tokens the suggestion read asks for: a group's picked parts, or the whole group without any.
public func finderMuscleTokens(_ f: FinderFilters) -> Set<String> {
    var out = Set<String>()
    for g in SubMuscles.groups where f.groups.contains(g.id) {
        let ids = g.parts.map(\.id)
        let picked = ids.filter { f.parts.contains($0) }
        out.formUnion(picked.isEmpty ? ids : picked)
    }
    return out
}

/// Coarse groups the evaluation says are under their band → the chips that get „kevés".
public func finderGroups(coarse: Set<String>) -> Set<String> { Set(coarse.map(FinderItem.group(of:))) }

/// The server's suggestions as cards: uuid rows only, each once, at most five, labels in words.
public func finderSuggestions(_ s: WireSuggestions, limit: Int = 5) -> [FinderSuggestion] {
    var seen = Set<UUID>()
    var out: [FinderSuggestion] = []
    for x in s.suggestions {
        guard let id = UUID(uuidString: x.exercise.id), seen.insert(id).inserted else { continue }
        let raw = s.labels[x.exercise.id] ?? s.labels.first { $0.key.lowercased() == x.exercise.id.lowercased() }?.value
        let label: String? = switch raw {
        case "NO_EQUIPMENT": "nincs hozzá eszközöd"
        case "HURT_BEFORE": "legutóbb fájt"
        default: nil
        }
        out.append(FinderSuggestion(id: id, reason: x.reasonText, label: label))
        if out.count == limit { break }
    }
    return out
}

/// The add mode's picks in pick order, each with the loaded suggestion's prescription when one exists for it
/// (wherever it was ticked — spec §8.4/4).
public func finderPlanPicks(_ ids: [UUID], catalog: [WireCatalogItem], suggestions: WireSuggestions?)
    -> [(item: WireCatalogItem, prescription: Prescription?)] {
    ids.compactMap { id in
        guard let row = catalog.first(where: { UUID(uuidString: $0.id) == id }) else { return nil }
        let rx = suggestions?.suggestions.first { UUID(uuidString: $0.exercise.id) == id }?.prescription
        return (row, rx)
    }
}
