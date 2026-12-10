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
    var confirm = false
    var dragging: String?
    var dragOffset: CGFloat = 0

    /// An add, swap or move on `day`: the undo line's index would point at another place there, so it goes. An edit on
    /// another day keeps it.
    func structuralEdit(day: Int) { if deleted?.day == day { deleted = nil } }
}

/// While a ⋯ menu is open, a tap here closes it instead of acting.
struct DayEditMenuBackdrop: ViewModifier {
    let ui: DayEditUI
    var active = true
    func body(content: Content) -> some View {
        content.overlay {
            if active, ui.menuRow != nil {
                Color.clear.contentShape(Rectangle())
                    .onTapGesture { withAnimation(.snappy(duration: 0.2)) { ui.menuRow = nil } }
                    .accessibilityHidden(true)
            }
        }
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

    /// The small editors' fixed height; nil = a full-height sheet.
    var compactHeight: CGFloat? {
        switch self {
        case .reps: 580
        case .reserve: 520
        default: nil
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

    var coarse: String { coarseMuscle(muscle ?? "") }

    func isOn(_ taken: Set<String>) -> Bool { taken.contains(id.lowercased()) || taken.contains(name.lowercased()) }
}

/// „ezen a héten…" style reserve: 0 is „bukásig".
func dayEditReserve(_ n: Int) -> String { n == 0 ? "bukásig" : "\(n)" }

// MARK: - The small editor of one value (mezo-r36n9.138)

/// What a row's ismétlés or tartalék cell opens: the value big, its steppers (ismétlés 1–30 as min–max, min ≤ max;
/// tartalék 0–4, 0 = bukásig), the own-value line with „Visszaállítom az edzésmódra" (only this field's key; the
/// settings sheet keeps its reset-all) and „Kész". Every tap goes through the draft's edit API.
struct DayEditValueSheet: View {
    enum Field { case reps, reserve }

    let model: BlockBuilderModel
    let rowId: String
    let field: Field
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let draft = model.draft, let at = draft.locate(rowId) {
            let row = draft.days[at.day].exercises[at.index]
            let reps = field == .reps
            let key = reps ? "repRange" : "targetRir"
            let own = row.overrides.contains(key)
            VKSheetFrame(tone: .terheles, eyebrow: reps ? "Ismétlés" : "Tartalék", title: row.name) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(reps ? "\(row.repMin)–\(row.repMax)" : "\(row.targetRIR)")
                        .planFont(48, .medium).foregroundStyle(!reps && row.targetRIR == 0 ? PlanInk.warn : VK.fg)
                        .contentTransition(.numericText())
                    Text(reps ? "ismétlés" : (row.targetRIR == 0 ? "bukásig" : "tartalék"))
                        .planFont(15).foregroundStyle(VK.ink2)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
                VStack(spacing: 0) {
                    if reps {
                        line("Legalább", "\(row.repMin)", label: "Legkevesebb ismétlés",
                             down: { if row.repMin > 1 { edit { $0.setRepRange(day: at.day, at: at.index, min: row.repMin - 1, max: row.repMax) } } },
                             up: { if row.repMin < 30 { edit { $0.setRepRange(day: at.day, at: at.index, min: row.repMin + 1, max: max(row.repMax, row.repMin + 1)) } } })
                        Rectangle().fill(VK.fg.opacity(0.08)).frame(height: 0.5)
                        line("Legfeljebb", "\(row.repMax)", label: "Legtöbb ismétlés",
                             down: { if row.repMax > 1 { edit { $0.setRepRange(day: at.day, at: at.index, min: min(row.repMin, row.repMax - 1), max: row.repMax - 1) } } },
                             up: { if row.repMax < 30 { edit { $0.setRepRange(day: at.day, at: at.index, min: row.repMin, max: row.repMax + 1) } } })
                    } else {
                        line("Tartalék ismétlés", "\(row.targetRIR)", label: "Tartalék",
                             down: { if row.targetRIR > 0 { edit { $0.setReserve(day: at.day, at: at.index, row.targetRIR - 1) } } },
                             up: { if row.targetRIR < 4 { edit { $0.setReserve(day: at.day, at: at.index, row.targetRIR + 1) } } })
                        Text("0 = bukásig").planFont(12).foregroundStyle(VK.ink3)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 8)
                    }
                }
                .padding(.horizontal, 14)
                .background { VKGlass(radius: 18) }
                if own {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .top, spacing: 6) {
                            Circle().fill(PlanInk.accent).frame(width: 6, height: 6).padding(.top, 6)
                            Text("Ezt te állítottad; az edzésmód nem írja felül.").planFont(13).foregroundStyle(VK.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Button { edit { $0.resetToStyle(day: at.day, at: at.index, key: key) } } label: {
                            Text("Visszaállítom az edzésmódra").planFont(14, .semibold).foregroundStyle(VK.ink).underline()
                                .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                VKButton("Kész") { dismiss() }
            }
        }
    }

    private func edit(_ change: (inout BlockDraft) -> Void) {
        guard var d = model.draft else { return }
        change(&d)
        withAnimation(reduceMotion ? nil : .snappy) { model.draft = d }
    }

    private func line(_ title: String, _ text: String, label: String, down: @escaping () -> Void, up: @escaping () -> Void) -> some View {
        HStack {
            Text(title).planFont(15, .medium).foregroundStyle(VK.ink2)
            Spacer()
            DayEditStepper(text: text, label: label, down: down, up: up)
        }
        .frame(minHeight: 60)
    }
}

/// The builder's round stepper with any text in the middle.
struct DayEditStepper: View {
    let text: String
    let label: String
    let down: () -> Void
    let up: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            round("−", down)
            Text(text).planFont(19, .medium).foregroundStyle(VK.ink).lineLimit(1).fixedSize()
                .frame(minWidth: 30).contentTransition(.numericText())
            round("+", up)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(text)")
        .accessibilityAdjustableAction { $0 == .increment ? up() : down() }
    }

    private func round(_ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(symbol).planFont(19, .medium).foregroundStyle(VK.ink2)
                .frame(width: 44, height: 44)
                .background(Circle().fill(VK.fg.opacity(0.11)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }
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
