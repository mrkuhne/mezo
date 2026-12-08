import SwiftUI
import BoopDesign

// Étel colours (decision #140, owner 2026-11-28): one main colour — green — and two sub colours, honey and coral.
// Every score dimension wears its own shade of the three families. Since mezo-r36n9.229 (decisions #187-#195) the
// whole Étel room follows it: meal tones, macro marks and drawings live in EtelLook.swift and EtelMarks.swift.

/// Energy and the three macros — the kit's `VKMacro` (mezo-r36n9.288.22).
typealias DayMacro = VKMacro

enum EtelPalette {
    static let main = Color(hex: 0x3FBF8F)    // zöld
    static let honey = Color(hex: 0xF4C860)   // méz
    static let coral = Color(hex: 0xF28B6E)   // korall
    static let mint = Color(hex: 0x7FDCC0)
    /// The weakest marker — amber, never red (shame-free).
    static let amber = Color(red: 0.96, green: 0.78, blue: 0.38)
    /// „Eddig ma" on the day bars.
    static let eatenGrey = Color(white: 0.62)

    static func dimension(_ id: String) -> Color {
        switch id {
        case "macro": main
        case "micro": Color(hex: 0xA9D86B)            // lime
        case "who": coral
        case "fat_quality": honey
        case "nova": mint
        case "plant_diversity": Color(hex: 0x6CC46A)  // levél
        case "energy_density": Color(hex: 0xF5A65B)   // barack
        default: Color(hex: 0xF2A3B3)                 // rózsa (portion)
        }
    }

    static func dayMacro(_ key: DayMacro) -> Color {
        switch key {
        case .kcal: main
        case .protein: coral
        case .carbs: honey
        case .fat: mint
        }
    }
}
