import SwiftUI
import BoopDesign

// The macro views (VKMacroIcon / VKMacroTile / VKMacroChip) live in the kit since mezo-r36n9.288.22 (spec §12.6);
// what stays here maps the Kaja goals onto the drawn icons.

/// Burned (active) energy everywhere — the Kaja net-energy card, the workout summary, Ma's „Aktív energia”: the drawn
/// bolt, so the flame only ever means eaten kcal (owner 2026-12-08).
let burnedEnergyArt = "kaja-edzes-bolt"
let burnedEnergySymbol = "bolt.fill"

extension KVGoal {
    /// The goal's drawn icon: the macro icons for energy and macros, the factor icons where a factor matches, the
    /// micronutrient icon for the rest (minerals, vitamins, creatine).
    var art: String {
        switch key {
        case "kcal": DayMacro.kcal.art
        case "protein": DayMacro.protein.art
        case "carbs": DayMacro.carbs.art
        case "fat": DayMacro.fat.art
        case "fiber": "kaja-fiber"
        case "water": "kaja-water"
        case "sugar": "kaja-sugar"
        case "salt": "kaja-salt"
        case "satfat": "kaja-satfat"
        default: "kaja-micros"
        }
    }
}
