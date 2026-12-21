import BoopCore
import SwiftUI
import UIKit

// „Részletek" from the meal sheet (mezo-r36n9.240, spec §5.2): the meal's own page, opened at once from the saved meal,
// with its own store reading the meal's own day behind it. Also from „+" outside Étel, where no Étel store exists.

struct MealMomentDetail: View {
    let meal: BoopCore.Meal
    let undo: MealUndo
    /// The room's store when its day holds this meal: a delete then leaves the room's list at once (review I2).
    var hostStore: EtelStore?
    /// A correction was saved: the host reads its day again.
    let onSaved: () -> Void
    let onClose: () -> Void

    @Environment(\.foodClient) private var food
    @State private var own = EtelStore()
    @State private var loading: Task<Void, Never>?

    private var store: EtelStore { hostStore ?? own }

    var body: some View {
        // The Porcelán page opens its own pages (what it was made of, why the score) by pushing: a cover has no stack of
        // its own, so with the switch on it gets one. The old page pushes nothing.
        if PorcelanLook.on { NavigationStack { page.toolbar(.hidden, for: .navigationBar) } } else { page }
    }

    private var page: some View {
        MealDetailPage(store: store, initial: meal, label: etelSlotLabel(meal.slot),
                       onSaved: { reload(); onSaved() },
                       onDelete: { m, title in
                           let wait = loading
                           undo.delete(m, title: title, in: store, after: { await wait?.value })
                       },
                       onClose: onClose)
            .onAppear { if loading == nil, hostStore == nil { reload() } }
    }

    private func reload() {
        guard let food, hostStore == nil else { return }
        let day = mealDayNoon(meal.mealDate)
        loading = Task { await store.load(food: food, now: day) }
    }
}

/// The host's store when its day already holds the meal, else nil (the page reads the meal's day itself).
@MainActor
func mealDetailStore(host: EtelStore?, meal: BoopCore.Meal) -> EtelStore? {
    guard let host, host.day?.meals.contains(where: { $0.id == meal.id }) == true else { return nil }
    return host
}

/// Noon on the meal's own day (`yyyy-MM-dd`, the phone's zone): the day read never lands on its neighbour.
func mealDayNoon(_ ymd: String, calendar: Calendar = .current) -> Date {
    let parts = ymd.split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3 else { return BoopClock.now() }
    return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)) ?? BoopClock.now()
}

/// The deferred delete with Visszavonás, shared by the Étel room and the meal moment's page. The toast lives on the host,
/// because the page is already gone after Törlés.
@MainActor @Observable
final class MealUndo {
    /// The toast's length; the server delete fires when it runs out.
    static let seconds = 6.0
    static let notYet = "Most nem tudom törölni — próbáld újra."

    private(set) var pending: UUID?
    private(set) var line: String?
    @ObservationIgnored private var stores: [UUID: EtelStore] = [:]
    /// Shows a line on the host's toast.
    @ObservationIgnored var onToast: (String) -> Void = { _ in }
    /// Takes a line off the host's toast if it is the one showing.
    @ObservationIgnored var onClear: (String) -> Void = { _ in }
    /// A delete went through: the host reads its day again.
    @ObservationIgnored var onCommitted: () async -> Void = {}
    @ObservationIgnored var wait: (Double) async -> Void = { try? await Task.sleep(for: .seconds($0)) }

    /// The toast's action while it shows this undo line.
    func action(for toast: String?) -> String? { pending != nil && toast != nil && toast == line ? "Visszavonás" : nil }

    /// Takes a logged meal off the page now; the server deletes it when the Visszavonás toast runs out.
    func delete(_ m: BoopCore.Meal, title: String, in store: EtelStore) {
        if let older = pending, older != m.id { Task { await commit(older) } }
        guard store.removeLocally(m) else { return }
        pending = m.id
        stores[m.id] = store
        let text = "Töröltem: \(title)"
        line = text
        onToast(text)
        Task {
            await wait(Self.seconds)
            await commit(m.id)
        }
    }

    /// Törlés on a page whose day may still be loading: it waits for the read, then deletes; a meal the read did not
    /// bring stays, with a line saying so.
    func delete(_ m: BoopCore.Meal, title: String, in store: EtelStore, after ready: @escaping () async -> Void) {
        Task {
            await ready()
            if store.day?.meals.contains(where: { $0.id == m.id }) == true {
                delete(m, title: title, in: store)
            } else {
                onToast(Self.notYet)
            }
        }
    }

    func undo() {
        guard let id = pending, let store = stores.removeValue(forKey: id) else { return }
        store.undoDelete(id)
        pending = nil
        if let line { onClear(line) }
    }

    /// Leaving the room or the app: every waiting delete goes now, and its Visszavonás leaves with it. A background task
    /// lets the request finish after the app leaves the screen.
    func commitAllNow() {
        guard pending != nil else { return }
        pending = nil
        if let line { onClear(line) }
        line = nil
        let all = stores; stores = [:]
        let task = UIApplication.shared.beginBackgroundTask(withName: "boop.meal-delete")
        Task {
            var seen = Set<ObjectIdentifier>()
            for store in all.values where seen.insert(ObjectIdentifier(store)).inserted {
                if let refused = await store.commitAllDeletes() { onToast(refused) }
            }
            if task != .invalid { UIApplication.shared.endBackgroundTask(task) }
        }
    }

    private func commit(_ id: UUID) async {
        if pending == id { pending = nil }
        guard let store = stores.removeValue(forKey: id), store.isPendingDelete(id) else { return }
        if let refused = await store.commitDelete(id) { onToast(refused) } else { await onCommitted() }
    }
}
