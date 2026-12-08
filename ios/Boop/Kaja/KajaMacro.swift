import SwiftUI
import BoopDesign

// Energy and the three macros wear one drawn 3D icon each, the same everywhere they appear (owner 2026-12-08: every
// element that repeats looks the same): the reward sheet, the composer's totals and plate lines, the logged meal,
// recipe and pantry pages, the Kaja timeline. Canon: spec 2026-12-07-boop-vilagos-ujrahuzas §12.6 (mezo-r36n9.298).

extension DayMacro {
    /// The drawn icon in `Assets.xcassets/Kaja` (kcal flame, protein drumstick, carbs loaf, fat avocado).
    var art: String {
        switch self {
        case .kcal: "kaja-macro-kcal"
        case .protein: "kaja-protein"
        case .carbs: "kaja-macro-carbs"
        case .fat: "kaja-macro-fat"
        }
    }
    /// What it is, in words.
    var word: String {
        switch self { case .kcal: "kcal"; case .protein: "fehérje"; case .carbs: "szénhidrát"; case .fat: "zsír" }
    }
    /// The unit after the number.
    var unit: String { self == .kcal ? "kcal" : "g" }
    /// The Kaja canon colour (§12.1).
    var hue: Color {
        switch self { case .kcal: VKHue.kaja.light; case .protein: VK.protein; case .carbs: VK.carbs; case .fat: VK.fat }
    }
    /// The spoken unit for VoiceOver.
    var spokenUnit: String { self == .kcal ? "kilokalória" : "gramm" }
}

/// Burned (active) energy everywhere — the Kaja net-energy card, the workout summary, Ma's „Aktív energia”: the drawn
/// bolt, so the flame only ever means eaten kcal (owner 2026-12-08).
let burnedEnergyArt = "kaja-edzes-bolt"
let burnedEnergySymbol = "bolt.fill"

/// The macro's drawn icon; decorative (its row or tile speaks).
struct KajaMacroIcon: View {
    let macro: DayMacro
    var size: CGFloat = 18
    var body: some View {
        Image(macro.art).resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true)
    }
}

/// One macro as a tile: icon, number, then what it is ("g fehérje"). The reward sheet and `EtelMacroTiles` share it.
struct KajaMacroTile: View {
    let macro: DayMacro
    /// nil = not known ("–").
    let value: String?
    var numberSize: CGFloat = 20
    @Environment(\.nkRoomLook) private var look

    var body: some View {
        VStack(spacing: 4) {
            KajaMacroIcon(macro: macro, size: 26).opacity(value == nil ? 0.45 : 1)
            Text(value ?? "–").nkFont(numberSize, .medium).monospacedDigit()
                .foregroundStyle(value == nil ? .white.opacity(0.6) : .white)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(macro == .kcal ? "kcal" : "g \(macro.word)").nkFont(11).foregroundStyle(.white.opacity(0.7))
                .lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 11).padding(.horizontal, 3)
        .background {
            if look.card?.shine == true { KajaGlass(radius: 18) }
            else { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.black.opacity(0.2)) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(macro.word): \(value.map { "\($0) \(macro.spokenUnit)" } ?? "nincs adat")")
    }
}

/// One macro inline: small icon, then the amount ("12 g"). Plate lines and the timeline.
struct KajaMacroChip: View {
    let macro: DayMacro
    let amount: Double
    var iconSize: CGFloat = 16
    var font: Font = .custom(Lagy.outfitFamily, size: 12.5).weight(.medium)
    /// Draws the capsule behind it (plate lines); the timeline leaves it bare.
    var capsule = true

    var body: some View {
        HStack(spacing: 3) {
            KajaMacroIcon(macro: macro, size: iconSize)
            Text(macro == .kcal ? "\(huInt(Int(amount.rounded())))" : "\(Int(amount.rounded())) g")
                .font(font).foregroundStyle(.white.opacity(0.9)).monospacedDigit()
        }
        .padding(.horizontal, capsule ? 8 : 0).frame(minHeight: capsule ? 26 : nil)
        .background { if capsule { Capsule().fill(.white.opacity(0.08)) } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(macro.word) \(Int(amount.rounded())) \(macro.spokenUnit)")
    }
}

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
