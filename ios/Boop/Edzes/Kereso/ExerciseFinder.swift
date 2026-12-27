import SwiftUI
import BoopCore
import BoopDesign

// MARK: - The shared exercise finder (mezo-r36n9.372)

// One finder for Egyedi edzés, the mezociklus day and the swap during a workout (spec
// `2026-12-10-boop-gyakorlatkereso-design.md`, approved spike `spike/boop-gyakorlatkereso`). The sheets that open it
// feed it data and turn its picks into their own add / replace / swap calls; it ranks nothing — the order of the
// Ajánlom cards is the server's, the rest is `finderSections`.

struct FinderConfig {
    let mode: FinderMode
    let eyebrow: String
    let title: String
    /// Replace modes: the row being replaced, pinned under the title.
    var outgoing: FinderItem? = nil
    /// „Ma terv: 3 × 8 · legutóbb 80 kg × 8".
    var outgoingLine: String? = nil
    /// Muscle groups the week is short of: a „kevés" badge on their chip (mezociklus add).
    var underBandGroups: Set<String> = []
    var suggestedHeader: String = "Ajánlom"
}

struct ExerciseFinder<Top: View>: View {
    let config: FinderConfig
    let items: [FinderItem]
    let history: FinderHistory
    let suggestions: [FinderSuggestion]
    let suggestionsFailed: Bool
    let loading: Bool
    let excludedIds: Set<UUID>
    let excludedNames: Set<String>
    let lacks: (FinderItem) -> Bool
    /// The server said it hurt last time: a quiet „legutóbb fájt" on the row (never hidden).
    let hurt: (FinderItem) -> Bool
    /// The catalogue could not be read (offline, server error): a note instead of the endless spinner.
    let unreachable: Bool
    /// A line that must stay in sight while a pick is being saved or after it failed („Cserélem…", the problem).
    let notice: String?
    @Binding var filters: FinderFilters
    let busy: Bool
    /// Single modes: one id. Add mode: the selection in pick order.
    let onPick: ([UUID]) -> Void
    let top: Top

    @State var selection = FinderSelection()
    @State var path: [UUID] = []
    @ScaledMetric(relativeTo: .body) private var cardHeight: CGFloat = 176
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    init(config: FinderConfig, items: [FinderItem], history: FinderHistory, suggestions: [FinderSuggestion],
         suggestionsFailed: Bool, loading: Bool = false, excludedIds: Set<UUID> = [], excludedNames: Set<String> = [],
         lacks: @escaping (FinderItem) -> Bool = { _ in false }, hurt: @escaping (FinderItem) -> Bool = { _ in false },
         unreachable: Bool = false, notice: String? = nil, filters: Binding<FinderFilters>, busy: Bool = false,
         initialSelection: [UUID] = [], onPick: @escaping ([UUID]) -> Void, @ViewBuilder top: () -> Top) {
        self.config = config; self.items = items; self.history = history; self.suggestions = suggestions
        self.suggestionsFailed = suggestionsFailed; self.loading = loading; self.excludedIds = excludedIds
        self.excludedNames = excludedNames; self.lacks = lacks; self.hurt = hurt; self.unreachable = unreachable
        self.notice = notice; _filters = filters; self.busy = busy
        self.onPick = onPick; self.top = top()
        _selection = State(initialValue: FinderSelection(initialSelection))
    }

    var result: FinderResult { result(for: filters) }
    /// The sections for given filters: the Porcelán face passes its own live binding's value, because a binding read
    /// through a stored copy of this view hands back the value of its last update.
    func result(for filters: FinderFilters) -> FinderResult {
        finderSections(items: items, history: history, filters: filters, excludedIds: excludedIds,
                       excludedNames: excludedNames, suggestions: suggestions, lacks: lacks)
    }
    var byId: [UUID: FinderItem] {
        Dictionary((items + [config.outgoing].compactMap { $0 }).map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    }

    var body: some View {
        // Átépítés 17: the Porcelán face (`Porcelan/EdzesAloldalak/PExerciseFinder.swift`) — the same inputs, the same
        // selection and path, the same `finderSections`; only the face differs.
        PExerciseFinder(finder: self, selection: $selection, path: $path, filters: $filters)
    }

}

extension ExerciseFinder where Top == EmptyView {
    init(config: FinderConfig, items: [FinderItem], history: FinderHistory, suggestions: [FinderSuggestion],
         suggestionsFailed: Bool, loading: Bool = false, excludedIds: Set<UUID> = [], excludedNames: Set<String> = [],
         lacks: @escaping (FinderItem) -> Bool = { _ in false }, hurt: @escaping (FinderItem) -> Bool = { _ in false },
         unreachable: Bool = false, notice: String? = nil, filters: Binding<FinderFilters>, busy: Bool = false,
         initialSelection: [UUID] = [], onPick: @escaping ([UUID]) -> Void) {
        self.init(config: config, items: items, history: history, suggestions: suggestions,
                  suggestionsFailed: suggestionsFailed, loading: loading, excludedIds: excludedIds,
                  excludedNames: excludedNames, lacks: lacks, hurt: hurt, unreachable: unreachable, notice: notice,
                  filters: filters, busy: busy,
                  initialSelection: initialSelection, onPick: onPick) { EmptyView() }
    }
}
