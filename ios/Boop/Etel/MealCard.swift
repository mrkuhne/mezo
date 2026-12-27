import SwiftUI
import BoopCore
import BoopDesign

/// Which dimension of which meal a sheet explains.
struct DimensionSelection: Identifiable {
    let entry: DimensionEntry
    let mealTitle: String
    let coachNote: String?
    var id: String { "\(mealTitle)-\(entry.id)" }
}

