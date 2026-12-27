import SwiftUI
import BoopCore
import BoopDesign

// A logged meal's own page in the recipe page's look (mezo-r36n9.227, decision #156): the photo head, the numbers,
// Boop's evaluation, its eight dimensions, the blood-sugar response, what it was made of; Javítás · Törlés at the bottom. Javítás opens the composer pre-filled from this page; Törlés closes the
// page and the room takes the meal off with a few seconds of Visszavonás.

struct MealDetailPage: View {
    /// The room look the page was opened with (Étel or Kaja); its drawers keep it.
    @Environment(\.nkRoomLook) var look
    let store: EtelStore
    /// The meal as it was when the page opened; after a correction the page reads it again from the day by id.
    let initial: BoopCore.Meal
    let label: String
    /// The composer saved over the meal: the room reloads the day (the page shows the toast itself).
    let onSaved: () -> Void
    /// Törlés: the page is already closing; the room starts the deferred delete.
    let onDelete: (BoopCore.Meal, String) -> Void
    let onClose: () -> Void
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State var composer: MealStart?
    /// The page is a full-screen cover: the room's sheets and toast cannot show over it, so it keeps its own.
    @State var drawer: MealDrawer?
    @State var toast: String?

    var meal: BoopCore.Meal { store.day?.meals.first { $0.id == initial.id } ?? initial }
    var coach: MealCoach? { store.coach[meal.id] }
    var title: String { mealTitle(meal, slotLabel: label) }
    var online: Bool { ritmus?.online ?? true }

    /// The face: Porcelán with the „Új kinézet" switch on (`Porcelan/EtelOldalak/PMealPage.swift`), else this one —
    /// one state, one store, one composer; every host that opens a meal lands on the face the switch picks.
    var body: some View {
        porcelain
    }

}

/// Correction and delete need the net in this slice (no outbox path for them).
let etelEditOfflineLine = "Javítani és törölni net kell — most nincs."
