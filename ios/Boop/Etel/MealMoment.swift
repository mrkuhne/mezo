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

/// One per host (the shell, the Étel room, the recipe page): it owns the gate, the sheet's item and the toast callback.
@MainActor @Observable
final class MealMomentModel {
    private(set) var presented: MealMoment?
    @ObservationIgnored private var gate = MealMomentGate()
    @ObservationIgnored var onToast: (String) -> Void = { _ in }

    /// The host's own sheet (a composer, the recipe form) is up.
    func opened() { gate.surface = .open }

    /// The host is about to clear its sheet: a moment arriving now waits until it is gone.
    func willClose() { gate.surface = .closing }

    /// A save answered. A moment opens the sheet when the page is clear, waits while the host's sheet goes, and is a
    /// toast when anything else is up.
    func arrive(_ saved: MealSaved) { act(gate.arrive(saved)) }

    /// A composer finished. `current` is false when its sheet is no longer the open one (swiped away before the save
    /// answered): then the toast is enough. nil = he backed out; the composer is closing either way.
    func composerDone(_ saved: MealSaved?, current: Bool) {
        guard current else { if let saved { onToast(saved.toast) }; return }
        willClose()
        if let saved { arrive(saved) }
    }

    /// The host's own sheet is gone.
    func surfaceClosed() { act(gate.surfaceClosed()) }

    /// The meal sheet is gone (a swipe, „Vissza a naphoz" or „Részletek").
    func momentClosed() {
        presented = nil
        act(gate.surfaceClosed())
    }

    private func act(_ action: MealMomentAction) {
        switch action {
        case .none: break
        case .present(let moment): presented = moment
        case .toast(let text): onToast(text)
        }
    }
}

extension View {
    /// The single presenter of the meal sheet, used by the shell, the Étel room and the recipe page.
    func mealMoment(_ model: MealMomentModel) -> some View {
        modifier(MealMomentPresenter(model: model))
    }
}

private struct MealMomentPresenter: ViewModifier {
    @Bindable var model: MealMomentModel

    func body(content: Content) -> some View {
        // Read the item here so the page re-renders when it flips (boop-ios.md §9).
        content.sheet(item: Binding(get: { [p = model.presented] in p }, set: { if $0 == nil { model.momentClosed() } })) { moment in
            MealMomentPlaceholder(moment: moment)
        }
    }
}

/// Stand-in until the sheet lands (step 7).
private struct MealMomentPlaceholder: View {
    let moment: MealMoment
    var body: some View {
        Text(moment.meal.title ?? "").nkFont(18).foregroundStyle(.white).presentationDetents([.medium])
            .presentationBackground(NK.ground)
    }
}
