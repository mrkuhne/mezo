import SwiftUI
import BoopDesign

/// One saved „saját edzés" on the Egyedi edzés page.
struct EdzesFulCustomWorkout: Equatable, Identifiable {
    var id: String
    var name: String
    var detail: String
    var muscles: String
}

