import BoopCore
import BoopDesign
import SwiftUI

/// A meal just saved with a score (mezo-r36n9.240, spec §5): the short result sheet shows it. `quiet` holds the lines of
/// today's toast that still matter („a fotó még a telefonon vár", „<recept> elmentve").
struct MealMoment: Identifiable, Equatable {
    let meal: BoopCore.Meal
    let quiet: [String]
    var id: UUID { meal.id }
}

/// What a successful save gives its host: the sheet, or today's toast (spec §5.1). Every moment also carries the full
/// toast, used when the sheet cannot open (he has moved on to another page).
enum MealSaved: Equatable {
    case moment(MealMoment, toast: String)
    case toast(String)

    /// A meal with a score that is not a drink opens the sheet; a score of 0 is still a score. Anything else is a toast.
    static func of(_ meal: BoopCore.Meal, toast: String, quiet: [String]) -> MealSaved {
        meal.slot != MealKind.drink.fixedSlot && meal.score != nil ? .moment(MealMoment(meal: meal, quiet: quiet), toast: toast) : .toast(toast)
    }

    var toast: String {
        switch self {
        case .moment(_, let toast), .toast(let toast): toast
        }
    }
}

/// A meal save from a tap: saved (sheet or toast) or failed with today's sentence.
enum MealSaveOutcome: Equatable { case saved(MealSaved), failed(String) }

/// „Mentem, és rögzítem mára": the recipe's own save is a quiet line of the sheet; a failed log is today's combined toast.
func savedAndLoggedResult(recipeName: String, _ logged: MealSaveOutcome) -> MealSaved {
    switch logged {
    case .saved(.moment(let m, let toast)):
        .moment(MealMoment(meal: m.meal, quiet: ["\(recipeName) elmentve"] + m.quiet), toast: "\(recipeName) elmentve · " + toast)
    case .saved(.toast(let toast)): .toast("\(recipeName) elmentve · " + toast)
    case .failed(let why): .toast("\(recipeName) elmentve — " + why.lowercased())
    }
}

enum MealMomentAction: Equatable { case none, present(MealMoment), toast(String) }

/// When the one shared presenter may open the sheet (spec §5.4). The composer (or other sheet) must be gone first; a
/// save that answers after he has opened something else is only a toast.
struct MealMomentGate {
    enum Surface: Equatable {
        /// Nothing of the host's is up: the sheet may open.
        case clear
        /// Something is up (another page, or the sheet itself): a moment becomes its toast.
        case open
        /// The host's sheet is on its way out: a moment waits for `surfaceClosed()`.
        case closing
    }

    var surface: Surface = .clear
    private var waiting: MealMoment?

    mutating func arrive(_ saved: MealSaved) -> MealMomentAction {
        guard case .moment(let moment, let toast) = saved else { return .toast(saved.toast) }
        switch surface {
        case .clear: surface = .open; return .present(moment)
        case .closing: waiting = moment; return .none
        case .open: return .toast(toast)
        }
    }

    mutating func surfaceClosed() -> MealMomentAction {
        if let moment = waiting {
            waiting = nil; surface = .open
            return .present(moment)
        }
        surface = .clear
        return .none
    }
}

/// One per host (the shell, the Étel room, the recipe page): it owns the gate, the sheet's item, the „Részletek" page,
/// the shared deferred delete and the toast callback.
@MainActor @Observable
final class MealMomentModel {
    private(set) var presented: MealMoment?
    /// The meal page opened from the sheet's „Részletek", after the sheet has gone.
    var details: BoopCore.Meal?
    let undo = MealUndo()
    /// The host's own Étel store (the room): „Részletek" deletes from it when its day holds the meal.
    @ObservationIgnored weak var hostStore: EtelStore?
    /// Seconds the sheet has to appear before it counts as dropped (another presentation of the host was up).
    @ObservationIgnored var shownTimeout: Double = 1.5
    @ObservationIgnored private var shown = false
    @ObservationIgnored private var fallbackToast: String?
    @ObservationIgnored private var gate = MealMomentGate()
    /// „Részletek" was pressed: the page opens once the sheet is gone.
    @ObservationIgnored private var detailsAfter: BoopCore.Meal?
    @ObservationIgnored var onToast: (String) -> Void = { _ in } { didSet { undo.onToast = onToast } }
    /// Takes a line off the host's toast if it is the one showing (the undo line).
    @ObservationIgnored var onClear: (String) -> Void = { _ in } { didSet { undo.onClear = onClear } }
    /// The host reads its day again (a correction or a delete from the meal page).
    @ObservationIgnored var onRefresh: () -> Void = {} { didSet { let r = onRefresh; undo.onCommitted = { r() } } }

    /// The host's own sheet (a composer, the recipe form) is up.
    func opened() { gate.surface = .open }

    /// The host is about to clear its sheet: a moment arriving now waits until it is gone.
    func willClose() { gate.surface = .closing }

    /// A save answered. A moment opens the sheet when the page is clear, waits while the host's sheet goes, and is a
    /// toast when anything else is up.
    func arrive(_ saved: MealSaved) {
        fallbackToast = saved.toast
        act(gate.arrive(saved))
    }

    /// The sheet is on screen.
    func sheetShown() { shown = true }

    /// A composer finished. `current` is false when its sheet is no longer the open one (swiped away before the save
    /// answered): then the toast is enough. nil = he backed out; the composer is closing either way.
    func composerDone(_ saved: MealSaved?, current: Bool) {
        guard current else { if let saved { onToast(saved.toast) }; return }
        willClose()
        if let saved { arrive(saved) }
    }

    /// The host's own sheet is gone.
    func surfaceClosed() { act(gate.surfaceClosed()) }

    /// „Részletek": the sheet goes first, then the meal page opens over the same page.
    func openDetails() {
        guard let moment = presented else { return }
        detailsAfter = moment.meal
        presented = nil
    }

    /// The sheet's binding: a swipe or „Vissza a naphoz".
    func dismissMoment() { presented = nil }

    /// The sheet is gone (its `onDismiss`): the meal page opens if asked, else the page is clear again.
    func momentGone() {
        presented = nil
        if let meal = detailsAfter { detailsAfter = nil; details = meal } else { act(gate.surfaceClosed()) }
    }

    /// The meal page is gone.
    func detailsGone() {
        details = nil
        act(gate.surfaceClosed())
    }

    private func act(_ action: MealMomentAction) {
        switch action {
        case .none: break
        case .present(let moment):
            presented = moment
            shown = false
            let toast = fallbackToast, wait = shownTimeout
            // SwiftUI drops a sheet asked for while another presentation of the host is up, and never says so: the
            // toast comes instead and the page is clear again (review I1).
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(wait))
                guard let self, presented == moment, !shown else { return }
                presented = nil
                act(gate.surfaceClosed())
                if let toast { onToast(toast) }
            }
        case .toast(let text): onToast(text)
        }
    }
}

extension View {
    /// The single presenter of the meal sheet and its „Részletek" page, used by the shell, the Étel room and the recipe
    /// page. A sheet over the page, never an overlay inside another sheet (#143).
    func mealMoment(_ model: MealMomentModel) -> some View {
        modifier(MealMomentPresenter(model: model))
    }
}

private struct MealMomentPresenter: ViewModifier {
    @Bindable var model: MealMomentModel

    func body(content: Content) -> some View {
        // Read the items here so the page re-renders when they flip (boop-ios.md §9).
        content
            .sheet(item: Binding(get: { [p = model.presented] in p }, set: { if $0 == nil { model.dismissMoment() } }),
                   onDismiss: { model.momentGone() }) { moment in
                // the Porcelán face behind the switch (`mezo-r36n9.421.41`); the gate and the details page are shared
                Group {
                    if PorcelanLook.on { PMealMomentSheet(moment: moment) { model.openDetails() } }
                    else { MealMomentSheet(moment: moment) { model.openDetails() } }
                }
                .onAppear { model.sheetShown() }
            }
            .fullScreenCover(item: Binding(get: { [d = model.details] in d }, set: { if $0 == nil { model.details = nil } }),
                             onDismiss: { model.detailsGone() }) { meal in
                MealMomentDetail(meal: meal, undo: model.undo, hostStore: mealDetailStore(host: model.hostStore, meal: meal), onSaved: { model.onRefresh() }, onClose: { model.details = nil })
                    .environment(\.nkRoomLook, EtelLook.kaja)
            }
    }
}

#if DEBUG
extension MealMoment {
    /// `-previewMealMoment ot|ketto|foto`: an invented meal (5 stars, 2 stars, photo waiting) through the shared presenter.
    static func preview(_ kind: String?) -> MealMoment? {
        let (title, score, quiet): (String, Double, [String]) = switch kind {
        case "ot": ("Lazac, quinoa, sült zöldség", 0.91, [])
        case "ketto": ("Rántott sajt hasábburgonyával", 0.34, [])
        case "foto": ("Csirkés tál avokádóval", 0.74, ["a fotó még a telefonon vár"])
        default: ("", 0, [])
        }
        guard !title.isEmpty else { return nil }
        let meal = BoopCore.Meal(id: UUID(), slot: "lunch", loggedAt: BoopClock.now(), mealDate: "2026-11-30", title: title,
                                 macros: Macros(kcal: 612, p: 41, c: 58, f: 22), score: score)
        return MealMoment(meal: meal, quiet: quiet)
    }
}
#endif
