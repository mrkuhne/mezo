import SwiftUI
import BoopDesign
import BoopCore

/// The delete confirmation of a run or a template (spec 2026-12-08 §7.5): the logged workouts, weights and records
/// stay; a template's runs are not touched. One place for the texts, used by the home and the detail page.
struct MezoDeleteRequest: Identifiable {
    let card: MezoCard
    var id: String { card.id }

    var title: String {
        switch card.kind {
        case .template: "Törlöd a(z) „\(card.title)” sablont?"
        case .planned: "Törlöd a(z) „\(card.title)” tervezett mezociklust?"
        case .running, .paused, .closed: "Törlöd a(z) „\(card.title)” mezociklust?"
        }
    }

    var message: String {
        switch card.kind {
        case .template: "A belőle futott mezociklusok megmaradnak."
        case .planned: "Még nem indult el, semmi nem vész el."
        case .running, .paused, .closed:
            "A terv és a zárójelentés eltűnik. A naplózott edzéseid és rekordjaid megmaradnak."
        }
    }

    /// What the toast says afterwards.
    var done: String {
        switch card.kind {
        case .template, .planned: "Törölve"
        case .running, .paused, .closed: "Törölve. Az edzéseid megmaradtak."
        }
    }
}

extension View {
    /// Asks, then deletes through the model. `onResult(true, text)` after it is gone, `(false, reason)` when the
    /// server refused (the model's Hungarian `lastError`).
    func mezoDeleteConfirm(_ request: Binding<MezoDeleteRequest?>, model: MezociklusokModel,
                           onResult: @escaping (Bool, String) -> Void) -> some View {
        confirmationDialog(request.wrappedValue?.title ?? "", isPresented: Binding(
            get: { request.wrappedValue != nil }, set: { if !$0 { request.wrappedValue = nil } }),
                           titleVisibility: .visible, presenting: request.wrappedValue) { r in
            PCSystemButton("Törlés", role: .destructive) {
                Task {
                    if await model.delete(r.card) { onResult(true, r.done) }
                    else { onResult(false, model.lastError ?? MezociklusokModel.message(.server)) }
                }
            }
            PCSystemButton("Mégsem", role: .cancel) {}
        } message: { r in
            Text(r.message)
        }
    }
}
