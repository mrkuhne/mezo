import Foundation
import Testing
@testable import BoopCore

private func item(_ name: String, _ muscle: String, id: UUID = UUID()) -> FinderItem {
    FinderItem(id: id, name: name, muscle: muscle)
}

private func rec(_ i: FinderItem, date: String?, sessions: Int = 2) -> FinderRecord {
    FinderRecord(catalogId: i.id, name: i.name, sessionCount: sessions,
                 recent: date.map { [RecordSet(weightKg: 50, reps: 8, date: $0)] } ?? [], best: nil)
}

private func run(_ items: [FinderItem], history: [FinderRecord] = [], _ f: FinderFilters = FinderFilters(gymOnly: false),
                 excludedIds: Set<UUID> = [], excludedNames: Set<String> = [], suggestions: [FinderSuggestion] = [],
                 lacks: @escaping (FinderItem) -> Bool = { _ in false }) -> FinderResult {
    finderSections(items: items, history: FinderHistory(history, items: items), filters: f, excludedIds: excludedIds,
                   excludedNames: excludedNames, suggestions: suggestions, lacks: lacks)
}

private func names(_ r: FinderResult, _ kind: FinderSection.Kind) -> [String] {
    r.sections.first { $0.kind == kind }?.items.map(\.name) ?? []
}

/// The finder's pure filter → sections step (mezo-r36n9.372, spec §2, §8.1, §8.4).
struct FinderSectionsTests {
    @Test func foldsAccentsAndCase() {
        let all = [item("Hátláb emelés", "back-lower"), item("Fekvenyomás", "chest-mid"), item("Guggolás", "quad")]
        #expect(run(all, FinderFilters(query: "hatlab", gymOnly: false)).sections.flatMap(\.items).map(\.name) == ["Hátláb emelés"])
        #expect(run(all, FinderFilters(query: "FEKVE", gymOnly: false)).sections.flatMap(\.items).map(\.name) == ["Fekvenyomás"])
    }

    @Test func excludesByIdAndByFoldedName() {
        let a = item("Evezés", "back-mid"), b = item("Fekvenyomás", "chest-mid"), c = item("Guggolás", "quad")
        let r = run([a, b, c], excludedIds: [a.id], excludedNames: ["fekvenyomas"])
        #expect(r.sections.flatMap(\.items).map(\.name) == ["Guggolás"])
    }

    @Test func groupChipsAndPartsFilter() {
        let all = [item("Evezés", "back-mid"), item("Lehúzás", "back-wide"), item("Fekvenyomás", "chest-mid")]
        #expect(run(all, FinderFilters(groups: ["back"], gymOnly: false)).shownCount == 2)
        #expect(run(all, FinderFilters(groups: ["back"], parts: ["back-wide"], gymOnly: false))
            .sections.flatMap(\.items).map(\.name) == ["Lehúzás"])
        // A part in another group does not narrow a group that has none picked.
        #expect(run(all, FinderFilters(groups: ["back", "chest"], parts: ["back-wide"], gymOnly: false)).shownCount == 2)
    }

    @Test func doneOnlyKeepsOnlyRecordedOnes() {
        let a = item("Evezés", "back-mid"), b = item("Lehúzás", "back-wide"), c = item("Húzódzkodás", "back-wide")
        let r = run([a, b, c], history: [rec(a, date: "2026-12-01"), rec(c, date: nil, sessions: 0)],
                    FinderFilters(gymOnly: false, doneOnly: true))
        #expect(names(r, .group("back")) == ["Evezés"])
    }

    @Test func gymToggleCountsWhatItHides() {
        let all = (0..<10).map { item("Gyakorlat \($0)", "back-mid") }
        let lacking = Set(all.prefix(3).map(\.id))
        let on = run(all, FinderFilters(gymOnly: true), lacks: { lacking.contains($0.id) })
        #expect(on.shownCount == 7)
        #expect(on.hiddenByGym == 3)
        let off = run(all, FinderFilters(gymOnly: false), lacks: { lacking.contains($0.id) })
        #expect(off.shownCount == 10)
        #expect(off.hiddenByGym == 0)
    }

    @Test func suggestionsComeFirstUnfilteredAndHideWhileTyping() {
        let a = item("Evezés", "back-mid"), b = item("Fekvenyomás", "chest-mid")
        let s = [FinderSuggestion(id: b.id, reason: "Mert.", label: nil), FinderSuggestion(id: a.id, reason: "Mert.", label: nil)]
        let r = run([a, b], FinderFilters(groups: ["back"], gymOnly: true), suggestions: s, lacks: { $0.id == b.id })
        #expect(r.sections.first?.kind == .suggested)
        #expect(names(r, .suggested) == ["Fekvenyomás", "Evezés"])
        #expect(names(run([a, b], FinderFilters(query: "eve", gymOnly: false), suggestions: s), .suggested).isEmpty)
    }

    @Test func recentOrderAndCap() {
        let all = (1...9).map { item("Gyakorlat \($0)", "back-mid") }
        var hist = all.prefix(8).enumerated().map { rec($1, date: "2026-11-\(10 + $0)") }
        hist.append(rec(all[8], date: nil, sessions: 5))
        let r = run(all, history: hist)
        let recent = names(r, .recent)
        #expect(recent.count == 8)
        #expect(recent.first == "Gyakorlat 8")
        #expect(!recent.contains("Gyakorlat 9"))  // undated sorts after the dated ones
        #expect(names(run(all, history: hist, FinderFilters(query: "gyak", gymOnly: false)), .recent).isEmpty)
    }

    @Test func groupsInBodyOrderAlphaInside() {
        let all = [item("Guggolás", "quad"), item("Zercher", "back-mid"), item("Ábrahám", "back-wide"), item("Fekve", "chest-mid")]
        let r = run(all)
        #expect(r.sections.map(\.kind) == [.group("back"), .group("chest"), .group("legs")])
        #expect(names(r, .group("back")) == ["Ábrahám", "Zercher"])
    }

    @Test func emptyResultHasNoSections() {
        let r = run([item("Evezés", "back-mid")], FinderFilters(query: "xyz", gymOnly: false))
        #expect(r.sections.isEmpty)
        #expect(r.shownCount == 0)
    }

    @Test func selectionIsOnePerExerciseAndKeepsPickOrder() {
        let a = UUID(), b = UUID()
        var s = FinderSelection()
        s.toggle(a); s.toggle(b); s.toggle(a); s.toggle(a)
        #expect(s.ids == [b, a])
        #expect(s.count == 2)
        #expect(s.contains(a))
    }

    @Test func narrowedReflectsEveryVisibleFilter() {
        #expect(!FinderFilters().isNarrowed)
        #expect(FinderFilters(query: "a").isNarrowed)
        #expect(FinderFilters(groups: ["back"]).isNarrowed)
        #expect(FinderFilters(doneOnly: true).isNarrowed)
    }
}
