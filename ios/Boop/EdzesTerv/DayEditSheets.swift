import SwiftUI
import Observation
import BoopCore
import BoopDesign

// The block builder's day editor (mezo-r36n9.116, spec 2026-11-20-boop-blokk-szerkeszto-design.md §6): the row's
// settings sheet, the add sheet (the sub-muscle dropdown, then up to five suggestions, then the full list — the
// multi-select look is the approved spike `spike/boop-izomreszek`, mezo-r36n9.127) and the swap sheet
// („Mire cseréljük a blokk végéig?"). The add and swap sheets wear the player's `SwapSheet` look. Every number and
// suggestion comes from the server; the sheets only call the draft's edit API.

/// The editor's transient screen state — the open ⋯ menu, the open sheet, the undo line, the drag, the confirm alert.
@MainActor @Observable
final class DayEditUI {
    var menuRow: String?
    var sheet: DayEditSheet?
    /// The row taken off last, where it was — the undo line puts it back.
    var deleted: (row: DraftExercise, day: Int, index: Int)?
    /// SPIKE (mezo-r36n9.593): what the day held after the delete. Another workout there, or an edit on a linked day,
    /// takes the undo line away.
    var deletedFrom: [String] = []
    var confirm = false
    var dragging: String?
    var dragOffset: CGFloat = 0

    /// An add, swap or move on `day`: the undo line's index would point at another place there, so it goes. An edit on
    /// another day keeps it.
    func structuralEdit(day: Int) { if deleted?.day == day { deleted = nil } }

    static func basis(_ draft: BlockDraft?, _ day: Int) -> [String] {
        guard let d = draft?.days[safe: day] else { return [] }
        return [d.workoutKey ?? ""] + (d.workoutKey == nil ? [] : d.exercises.map(\.rowKey))
    }
    func canUndo(_ draft: BlockDraft?) -> Bool {
        guard let deleted, draft?.days.indices.contains(deleted.day) == true else { return false }
        return draft?.alternates != true && deletedFrom.count <= 1 || Self.basis(draft, deleted.day) == deletedFrom
    }
}

enum DayEditSheet: Identifiable, Equatable {
    case settings(String)
    /// The small editors a row's ismétlés / tartalék cell opens (mezo-r36n9.138).
    case reps(String)
    case reserve(String)
    /// The day and the muscles the finder opens on (a finding's „add for this muscle").
    case add(Int, muscles: Set<String> = [])
    case swap(String)

    var id: String {
        switch self {
        case .settings(let id): "s\(id)"
        case .reps(let id): "r\(id)"
        case .reserve(let id): "v\(id)"
        case .add(let d, _): "a\(d)"
        case .swap(let id): "w\(id)"
        }
    }

}

extension BlockDraft {
    /// Where a row is now, by its stable key.
    func locate(_ id: String) -> (day: Int, index: Int)? {
        for (d, day) in days.enumerated() {
            if let i = day.exercises.firstIndex(where: { $0.id == id }) { return (d, i) }
        }
        return nil
    }
}

extension WireCatalogItem {
    /// The draft's add / replace take a catalogue row; nil for an id that is not a uuid.
    var asCatalog: CatalogExercise? {
        guard let uuid = UUID(uuidString: id) else { return nil }
        return CatalogExercise(id: uuid, slug: "", name: name, muscle: muscle ?? "", type: ExerciseType(wire: type), stim: 0, fatigue: 0)
    }

    func isOn(_ taken: Set<String>) -> Bool { taken.contains(id.lowercased()) || taken.contains(name.lowercased()) }
}

// MARK: - Add and swap: the shared exercise finder (mezo-r36n9.372)

/// What is already on the day: excluded from both sheets by catalogue id and by name.
private func dayEditExcluded(_ day: DraftDay?) -> (ids: Set<UUID>, names: Set<String>) {
    let rows = day?.exercises ?? []
    return (Set(rows.compactMap { $0.catalogId.flatMap(UUID.init(uuidString:)) }), Set(rows.map(\.name)))
}

/// The labels the suggestion read sent for the whole catalogue: „NO_EQUIPMENT" quiets a row.
private func dayEditLacks(_ s: WireSuggestions?, _ label: String = "NO_EQUIPMENT") -> (FinderItem) -> Bool {
    guard let labels = s?.labels, !labels.isEmpty else { return { _ in false } }
    let marked = Set(labels.filter { $0.value == label }.keys.compactMap(UUID.init(uuidString:)))
    return { marked.contains($0.id) }
}

struct DayEditAddSheet: View {
    let model: BlockBuilderModel
    let day: Int
    /// The picks in pick order, each with the style's prescription when the server suggested it.
    let onAdd: ([(WireCatalogItem, Prescription?)]) -> Void
    @State private var filters: FinderFilters
    @State private var answer: WireSuggestions?
    @State private var failed = false
    /// Every prescription the server sent while the sheet was open: a card ticked before a chip change keeps its own.
    @State private var known: [UUID: Prescription] = [:]
    @Environment(\.dismiss) private var dismiss

    init(model: BlockBuilderModel, day: Int, muscles: Set<String> = [],
         onAdd: @escaping ([(WireCatalogItem, Prescription?)]) -> Void) {
        self.model = model; self.day = day; self.onAdd = onAdd
        _filters = State(initialValue: FinderFilters(muscles: muscles))
    }

    var body: some View {
        let d = model.draft?.days[safe: day]
        let ex = dayEditExcluded(d)
        let under = finderGroups(coarse: Set(model.outside.filter { $0.fit == "below" }.map(\.muscle)))
        let tokens = finderMuscleTokens(filters)
        ExerciseFinder(config: FinderConfig(mode: .add, eyebrow: d?.name ?? "", title: "Mit tegyünk a napra?",
                                            underBandGroups: under,
                                            suggestedHeader: tokens.isEmpty ? "Ajánlom · a hét kevés izmaira" : "Ajánlom"),
                       items: model.finderItems, history: model.finderHistory,
                       suggestions: answer.map { finderSuggestions($0) } ?? [], suggestionsFailed: failed,
                       loading: model.catalogList.isEmpty && answer == nil && !failed,
                       excludedIds: ex.ids, excludedNames: ex.names,
                       lacks: dayEditLacks(answer), hurt: dayEditLacks(answer, "HURT_BEFORE"),
                       unreachable: model.catalogList.isEmpty, filters: $filters) { ids in
            onAdd(finderPlanPicks(ids, catalog: model.catalogList, suggestions: answer).map { pick in
                (pick.item, pick.prescription ?? UUID(uuidString: pick.item.id).flatMap { known[$0] })
            })
            dismiss()
        }
        .task { await model.loadFinderHistory() }
        .task(id: tokens) {
            // A chip change re-asks after a short settle; the cancelled read's late answer never wins (spec §8.4/6).
            if answer != nil {
                try? await Task.sleep(for: .milliseconds(250))
                if Task.isCancelled { return }
            }
            do {
                let a = try await model.suggest(mode: "add", day: day, muscles: tokens)
                guard !Task.isCancelled else { return }
                answer = a; failed = false
                for x in a.suggestions {
                    if let id = UUID(uuidString: x.exercise.id), let rx = x.prescription { known[id] = rx }
                }
            } catch {
                if Task.isCancelled { return }
                failed = true
            }
        }
    }
}

struct DayEditSwapSheet: View {
    let model: BlockBuilderModel
    let rowId: String
    let onPick: (WireCatalogItem, Prescription?) -> Void
    @State private var filters = FinderFilters()
    @State private var answer: WireSuggestions?
    @State private var failed = false
    @State private var started = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if let draft = model.draft, let at = draft.locate(rowId) {
            let row = draft.days[at.day].exercises[at.index]
            let ex = dayEditExcluded(draft.days[at.day])
            let rowUUID = row.catalogId.flatMap(UUID.init(uuidString:))
            // The catalogue row when it is there; otherwise the draft row itself, so the card never goes missing.
            let outgoing = rowUUID.flatMap { id in model.finderItems.first { $0.id == id } }
                ?? FinderItem(id: rowUUID ?? UUID(), name: row.name, muscle: row.muscleKey.isEmpty ? row.muscle : row.muscleKey,
                              type: ExerciseType(wire: row.type))
            let last = model.finderHistory.of(outgoing.id)?.last.map(finderSetText)
            ExerciseFinder(config: FinderConfig(mode: .replacePlan, eyebrow: "Mezociklus · \(draft.days[at.day].name)",
                                                title: "Mire cseréljük a mezociklus végéig?", outgoing: outgoing,
                                                outgoingLine: last.map { "legutóbb \($0)" }),
                           items: model.finderItems, history: model.finderHistory,
                           suggestions: answer.map { finderSuggestions($0) } ?? [], suggestionsFailed: failed,
                           loading: model.catalogList.isEmpty && answer == nil && !failed,
                           excludedIds: ex.ids, excludedNames: ex.names,
                           lacks: dayEditLacks(answer), hurt: dayEditLacks(answer, "HURT_BEFORE"),
                           unreachable: model.catalogList.isEmpty, filters: $filters) { ids in
                guard let pick = finderPlanPicks(ids, catalog: model.catalogList, suggestions: answer).first else { return }
                onPick(pick.item, pick.prescription)
                dismiss()
            }
            .task { await model.loadFinderHistory() }
            .task(id: rowId) {
                if !started {
                    started = true
                    filters = FinderFilters(groups: [FinderItem.group(of: row.muscleKey.isEmpty ? row.muscle : row.muscleKey)])
                }
                do {
                    let a = try await model.suggest(mode: "replace", day: at.day, outgoing: row)
                    guard !Task.isCancelled else { return }
                    answer = a; failed = false
                } catch {
                    if Task.isCancelled { return }
                    failed = true
                }
            }
        }
    }
}

extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}
