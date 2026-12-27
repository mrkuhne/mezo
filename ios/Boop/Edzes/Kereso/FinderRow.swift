import SwiftUI
import BoopCore
import BoopDesign

// The shared exercise finder's pieces (mezo-r36n9.372, approved spike `spike/boop-gyakorlatkereso`): the row picture,
// a list row, an Ajánlom card, the add mode's check mark, the last-set line.

/// „Hát · középső · rúd".
func finderRole(_ item: FinderItem) -> String {
    [SubMuscles.name(item.muscle), finderGearWord(item.gear)].compactMap { $0 }.joined(separator: " · ")
}

