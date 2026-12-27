import SwiftUI
import BoopCore
import BoopDesign

// The block builder (mezo-r36n9.83) — the approved spike's full screen with its own three-way bar, Izmok · Napok ·
// Blokk, on his real running block. Every number comes from the server's evaluator (`BlockBuilderModel`); the draft
// only holds his edits. One primary button: „Igazítsd a sávba" while a muscle is outside its band, else „Mentés".
// The Napok tab is the day editor (mezo-r36n9.116): reorder, add, swap, delete with undo, per-row settings.

struct BlockBuilderPage: View {
    enum Mode: String, CaseIterable { case izmok = "Izmok", napok = "Napok", blokk = "Mezociklus" }

    @State var model: BlockBuilderModel
    let onClose: () -> Void
    @State private var mode: Mode
    @State private var muscle: String?
    @State private var day = 0
    @State private var confirmLeave = false
    /// The technique picker, presented at page level (boop-ios.md §9).
    @State private var picking: TechniquePick?
    /// The day editor's menu, sheets, undo line and drag.
    @State private var edit = DayEditUI()
    /// Today's open workout's day, from the caller: that day's card is read-only.
    let lockedDay: BlockBuilderModel.LockedDay?
    /// „Új blokk" on the no-block state (mezo-r36n9.113): the caller presents the new-block flow.
    let onNewBlock: (() -> Void)?
    /// The muscle whose „miért?" sheet is up, presented at page level (boop-ios.md §9).
    @State private var whyMuscle: String?
    @State private var confirmDiscard = false
    @State private var discarding = false
    #if DEBUG
    @State private var previewApplied = false
    @State private var previewHianyApplied = false
    #endif
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Rutin wizard (mezo-r36n9.317): one tab shown as a step of the Rutin wizard — its own head and button, no tabs.
    struct WizardChrome { let step: Int, eyebrow: String, title: String, sub: String, weeks: Int; let back: () -> Void, next: () -> Void }
    var wizard: WizardChrome?
    /// The Egyedi edzés editor (mezo-r36n9.352): the model's one custom day, the head and summary on the hero panel, no
    /// tabs, no day pager, „Mentés" at the bottom. `onSaved` / `onDeleted` let the list re-read and say so.
    struct CustomChrome { let back: () -> Void; let onSaved: () -> Void; let onDeleted: () -> Void }
    var custom: CustomChrome?
    @State private var confirmDelete = false
    @State private var deleting = false

    init(model: BlockBuilderModel, initialMode: Mode = .izmok, lockedDay: BlockBuilderModel.LockedDay? = nil,
         wizard: WizardChrome? = nil, custom: CustomChrome? = nil,
         onNewBlock: (() -> Void)? = nil, onClose: @escaping () -> Void) {
        self.wizard = wizard
        self.custom = custom
        _model = State(initialValue: model)
        _mode = State(initialValue: initialMode)
        self.lockedDay = lockedDay
        self.onNewBlock = onNewBlock
        self.onClose = onClose
        #if DEBUG
        // Simulator review: `-previewBlokkPicker YES` opens the picker on the first day's second exercise.
        // A number picks the exercise (`-previewBlokkPicker 0`).
        if let v = UserDefaults.standard.string(forKey: "previewBlokkPicker") {
            _picking = State(initialValue: TechniquePick(day: 0, exercise: Int(v) ?? 1))
        }
        // `-previewBlokkWhy back` opens the „miért?" sheet of that muscle.
        if let m = UserDefaults.standard.string(forKey: "previewBlokkWhy") { _whyMuscle = State(initialValue: m) }
        #endif
    }

    var body: some View {
        Group {
            PBlokkPage(model: model, mode: mode, wizard: wizard, custom: custom, onNewBlock: onNewBlock, onClose: onClose)
        }
        .task { if model.phase == .loading, model.draft == nil { await model.load() } }
        .onChange(of: lockedDay, initial: true) { model.lockedDay = lockedDay }
    }

    #if DEBUG

    #endif

}

/// What a failed save says: the weeks and name refusals in the mezociklus screens' own words (an overlap with the next
/// planned run, a started week cut), everything else as the builder always said it.
func builderErrorText(_ error: PlanFetchError) -> String {
    switch error {
    case .conflict("TRAIN_MESO_WEEKS_OVERLAP"), .rejected("TRAIN_MESO_WEEKS_INVALID"), .rejected("TRAIN_DAY_NAME_INVALID"),
         .conflict("TRAIN_MESO_NOT_ACTIVE"):
        MezociklusokModel.message(error)
    default: planErrorText(error)
    }
}

// MARK: - The coverage hint (mezo-r36n9.114)

/// „Hétfőhöz", „Keddhez", „Csütörtökhöz" — the day the added row went to, lower-cased, in the allative.
func coverageAllative(_ dayName: String) -> String {
    switch dayName.prefix(3).lowercased() {
    case "hét": "hétfőhöz"
    case "ked": "keddhez"
    case "sze": "szerdához"
    case "csü": "csütörtökhöz"
    case "pén": "péntekhez"
    case "szo": "szombathoz"
    case "vas": "vasárnaphoz"
    default: dayName.lowercased() + "-hoz"
    }
}

/// „hétfőre", „keddre", „csütörtökre" — the day a proposal would go on, for VoiceOver.
func coverageSublative(_ dayName: String) -> String {
    switch dayName.prefix(3).lowercased() {
    case "hét": "hétfőre"
    case "ked": "keddre"
    case "sze": "szerdára"
    case "csü": "csütörtökre"
    case "pén": "péntekre"
    case "szo": "szombatra"
    case "vas": "vasárnapra"
    default: dayName.lowercased()
    }
}

