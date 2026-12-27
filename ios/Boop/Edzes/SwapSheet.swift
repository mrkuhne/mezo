import SwiftUI
import BoopCore
import BoopDesign

// MARK: - The reasoned swap (mezo-r36n9.66, spec §6.2)

// The look is the approved simulator spike (`spike/boop-gyakorlatcsere`, `CsereDemo.swift`, owner OK 2026-11-17):
// two optional chips, the server's ranked suggestions as cards (the first one lit), and the full catalogue behind
// *Minden gyakorlat*. Every suggestion, its reason and its last top set are the server's — the phone ranks nothing.
// The swap itself is still the player's one online write (`EdzesStore.swapExercise`).

/// What the swap sheet asks of the room. Closures rather than the store, like the rest of the player's inputs.
struct SwapActions {
    var gym: @MainActor () -> GymProfile = { GymProfile() }
    /// „Nem esik jól" already said today for this exercise of the workout.
    var discomforted: @MainActor (UUID) -> Bool = { _ in false }
    var substitutes: @MainActor (UUID) async -> Substitutes? = { _ in nil }
    /// The sentence to show when the change could not be saved, nil on success.
    var markMissing: @MainActor (MissingEdit) async -> String? = { _ in nil }
    var undoMissing: @MainActor (MissingEdit) async -> String? = { _ in nil }
    var setDiscomfort: @MainActor (Bool, UUID) async -> Bool = { _, _ in false }
    /// The owner's history per exercise (GET /api/train/exercise-records) for the finder's last-weight lines.
    var records: @MainActor () async -> [ExerciseRecord] = { [] }
}

struct SwapSheet: View {
    /// The workout's own row id of the exercise going out.
    let exerciseId: UUID
    let outgoing: SessionExercise?
    let catalog: [CatalogExercise]
    /// The names of today's exercises: none of them is offered again.
    let today: [String]
    let hue: Hue
    let actions: SwapActions
    let swapping: Bool
    let problem: String?
    /// True: the block's remaining days too; false: today only (owner, 2026-11-23 — the two are said apart).
    var wholeBlock = false
    let onPick: (CatalogExercise) -> Void
    let openGym: () -> Void

    private enum Load { case loading, ready(Substitutes), failed }
    @State private var load: Load = .loading
    @State private var filters = FinderFilters()
    @State private var records: [ExerciseRecord] = []
    @State private var started = false
    @State var note: String?
    /// The undo of the last change; the sentence when it could not be undone, nil when it was.
    @State var undo: (@MainActor () async -> String?)?
    /// A chip or *visszavonom* is talking to the server: a second tap waits (like the player's `swapping`).
    @State var busy = false
    /// The kinds to choose from when the exercise needs several portable ones.
    @State var asking: [EquipmentKind]?
    /// The chip lights at the tap, not when the server answers.
    @State var discomfortPending: Bool?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var outRow: CatalogExercise? { catalogRow(named: outgoing?.name, in: catalog) }
    var failed: Bool { if case .failed = load { true } else { false } }
    /// The suggestions read has finished one way or the other: an empty catalogue after it is not „still loading".
    private var answered: Bool { if case .loading = load { false } else { true } }

    var body: some View {
        let items = catalog.map(FinderItem.init)
        let byId = Dictionary(catalog.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let history = FinderHistory(records.map(FinderRecord.init), items: items)
        let out = outRow.map(FinderItem.init)
            ?? FinderItem(id: exerciseId, name: outgoing?.name ?? "Gyakorlat", muscle: outgoing?.muscle ?? "")
        let last = history.of(out.id)?.last.map(finderSetText)
        let planned = outgoing.map { "Ma terv: \($0.planned.count) sorozat" }
        let line = [planned, last.map { "legutóbb \($0)" }].compactMap { $0 }.joined(separator: " · ")
        let ready: Substitutes? = if case .ready(let s) = load { s } else { nil }
        ExerciseFinder(config: FinderConfig(mode: wholeBlock ? .replacePlan : .replaceNow,
                                            eyebrow: wholeBlock ? "Mezociklus végéig" : "Edzés közben",
                                            title: wholeBlock ? "Mire cseréljük a mezociklus végéig?" : "Mit csinálsz ma helyette?",
                                            outgoing: out, outgoingLine: line.isEmpty ? nil : line),
                       items: items, history: history,
                       suggestions: (ready?.suggestions ?? []).prefix(5).map { s in
                           let label: String? = switch ready?.labels[s.exercise.id] {
                           case .noEquipment?: "nincs hozzá eszközöd"
                           case .hurtBefore?: "legutóbb fájt"
                           default: nil
                           }
                           return FinderSuggestion(id: s.exercise.id, reason: s.reason, label: label)
                       },
                       suggestionsFailed: failed, loading: catalog.isEmpty && !answered,
                       excludedIds: [out.id], excludedNames: Set(today),
                       lacks: { item in
                           ready?.labels[item.id] == .noEquipment || byId[item.id].map { actions.gym().lacks($0) } == true
                       },
                       hurt: { ready?.labels[$0.id] == .hurtBefore },
                       unreachable: answered && catalog.isEmpty,
                       notice: swapping ? "Cserélem…" : problem,
                       filters: $filters, busy: swapping,
                       onPick: { ids in if let id = ids.first, let c = byId[id] { onPick(c) } }) {
            // Átépítés 17: the same chips, notes and door in Porcelán (`Porcelan/EdzesAloldalak/PSwapTop.swift`).
            porcelainTop
        }
        .task {
            if !started {
                started = true
                if !out.muscle.isEmpty { filters = FinderFilters(groups: [out.group]) }
            }
            await refresh()
        }
        .task { records = await actions.records() }
    }

    // MARK: The two chips

    /// One server conversation at a time; a tap while one runs is dropped.
    func guarded(_ work: @escaping @MainActor () async -> Void) {
        guard !busy else { return }
        busy = true
        Task { await work(); busy = false }
    }

    func toggleEquipment(_ out: CatalogExercise) async {
        if asking != nil { asking = nil; return }
        let gym = actions.gym()
        if gym.lacks(out) {
            var failure: String?
            for e in gym.edits(blocking: out) {
                if let problem = await actions.undoMissing(e) { failure = problem }
            }
            note = failure; undo = nil
            await refresh()
            return
        }
        switch missingEdit(for: out) {
        case .ask(let kinds)?: asking = kinds
        case let edit?: await apply(edit, out)
        case nil: break
        }
    }

    func apply(_ edit: MissingEdit, _ out: CatalogExercise) async {
        asking = nil
        if let failure = await actions.markMissing(edit) {
            note = failure; undo = nil
            return
        }
        switch edit {
        case .kind(let k): note = "„\(k.label)” kikapcsolva a termedben."
        case .exercise:
            note = (out.gear ?? []).contains(EquipmentKind.machine.rawValue)
                ? "Ez a gép hiányzik a termedből — a többi gép marad."
                : "Ez az eszköz hiányzik a termedből — a többi marad."
        case .ask: break
        }
        undo = { await actions.undoMissing(edit) }
        await refresh()
    }

    func toggleDiscomfort(_ on: Bool) async {
        discomfortPending = on
        let ok = await actions.setDiscomfort(on, exerciseId)
        discomfortPending = nil
        guard ok else {
            note = "Most nem tudtam feljegyezni — ehhez internet kell."; undo = nil
            return
        }
        if on {
            note = "Feljegyeztem. Olyat ajánlok, ami kíméli."
            undo = {
                await actions.setDiscomfort(false, exerciseId) ? nil : "Most nem tudtam visszavonni — ehhez internet kell."
            }
        } else {
            note = nil; undo = nil
        }
        await refresh()
    }

    // MARK: Loading

    func refresh() async {
        if let fresh = await actions.substitutes(exerciseId) { load = .ready(fresh) } else { load = .failed }
    }
}

