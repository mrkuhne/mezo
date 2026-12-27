import SwiftUI
import BoopCore
import BoopDesign

/// The muscles the „Izmok ezen a héten" card lists: the hardest-worked `top` this week, and how many more there are.
func muscleRows(_ bands: [MuscleBand], top: Int = 5) -> (rows: [MuscleBand], more: Int) {
    let sorted = bands.sorted { $0.current != $1.current ? $0.current > $1.current : $0.muscle < $1.muscle }
    let rows = Array(sorted.prefix(top))
    return (rows, bands.count - rows.count)
}

