import SwiftUI

// Energy and the three macros wear one drawn 3D icon each, the same everywhere they appear (owner 2026-12-08: every
// element that repeats looks the same). Canon: spec 2026-12-07-boop-vilagos-ujrahuzas §12.6; moved from the app's
// Kaja page into the kit in mezo-r36n9.288.22. The pictures live in the app's asset catalog (`Assets.xcassets/Kaja`).

/// Energy or one of the three macros.
public enum VKMacro: CaseIterable, Equatable, Sendable {
    case kcal, protein, carbs, fat

    /// The drawn icon's asset name (kcal flame, protein drumstick, carbs loaf, fat avocado).
    public var art: String {
        switch self {
        case .kcal: "kaja-macro-kcal"
        case .protein: "kaja-protein"
        case .carbs: "kaja-macro-carbs"
        case .fat: "kaja-macro-fat"
        }
    }
    /// What it is, in words.
    public var word: String {
        switch self { case .kcal: "kcal"; case .protein: "fehérje"; case .carbs: "szénhidrát"; case .fat: "zsír" }
    }
    /// The unit after the number.
    public var unit: String { self == .kcal ? "kcal" : "g" }
    /// The canon colour (§12.1).
    public var hue: Color {
        switch self { case .kcal: VKHue.kaja.light; case .protein: VK.protein; case .carbs: VK.carbs; case .fat: VK.fat }
    }
    /// The spoken unit for VoiceOver.
    public var spokenUnit: String { self == .kcal ? "kilokalória" : "gramm" }
}

/// The macro's drawn icon; decorative (its row or tile speaks).
public struct VKMacroIcon: View {
    let macro: VKMacro
    var size: CGFloat
    public init(macro: VKMacro, size: CGFloat = 18) { self.macro = macro; self.size = size }
    public var body: some View {
        if VKLook.current.atlas {
            // Living Atlas: a small mark in the macro's colour instead of the 3D picture
            Circle().fill(macro.hue).frame(width: size * 0.5, height: size * 0.5)
                .overlay(Circle().strokeBorder(macro.hue.opacity(0.35), lineWidth: size * 0.14).frame(width: size * 0.86, height: size * 0.86))
                .frame(width: size, height: size).accessibilityHidden(true)
        } else {
            Image(macro.art).resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true)
        }
    }
}

/// One macro as a tile: icon, number, then what it is ("g fehérje"). On glass in a shining room look, else on a dark
/// plate.
public struct VKMacroTile: View {
    let macro: VKMacro
    /// nil = not known ("–").
    let value: String?
    var numberSize: CGFloat
    @Environment(\.nkRoomLook) private var look

    public init(macro: VKMacro, value: String?, numberSize: CGFloat = 20) {
        self.macro = macro; self.value = value; self.numberSize = numberSize
    }

    public var body: some View {
        VStack(spacing: 4) {
            VKMacroIcon(macro: macro, size: 26).opacity(value == nil ? 0.45 : 1)
            Text(value ?? "–").nkFont(numberSize, .medium).monospacedDigit()
                .foregroundStyle(value == nil ? VK.fg.opacity(0.6) : VK.fg)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(macro == .kcal ? "kcal" : "g \(macro.word)").nkFont(11).foregroundStyle(VK.fg.opacity(0.7))
                .lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 11).padding(.horizontal, 3)
        .background {
            if look.card?.shine == true { VKGlass(radius: 18) }
            else { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(VK.scrim(0.2)) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(macro.word): \(value.map { "\($0) \(macro.spokenUnit)" } ?? "nincs adat")")
    }
}

/// One macro inline: small icon, then the amount ("12 g", kcal grouped the Hungarian way).
public struct VKMacroChip: View {
    let macro: VKMacro
    let amount: Double
    var iconSize: CGFloat
    var font: Font
    /// Draws the capsule behind it (plate lines); the timeline leaves it bare.
    var capsule: Bool

    public init(macro: VKMacro, amount: Double, iconSize: CGFloat = 16,
                font: Font = .custom(Lagy.outfitFamily, size: 12.5).weight(.medium), capsule: Bool = true) {
        self.macro = macro; self.amount = amount; self.iconSize = iconSize; self.font = font; self.capsule = capsule
    }

    public var body: some View {
        HStack(spacing: 3) {
            VKMacroIcon(macro: macro, size: iconSize)
            Text(macro == .kcal ? Self.grouped(Int(amount.rounded())) : "\(Int(amount.rounded())) g")
                .font(font).foregroundStyle(VK.fg.opacity(0.9)).monospacedDigit()
        }
        .padding(.horizontal, capsule ? 8 : 0).frame(minHeight: capsule ? 26 : nil)
        .background { if capsule { Capsule().fill(VK.fg.opacity(0.08)) } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(macro.word) \(Int(amount.rounded())) \(macro.spokenUnit)")
    }

    /// Thousands grouped with a no-break space, a real minus sign.
    static func grouped(_ n: Int) -> String {
        let digits = String(abs(n))
        var out = ""
        for (k, ch) in digits.reversed().enumerated() {
            if k > 0, k % 3 == 0 { out.append("\u{00A0}") }
            out.append(ch)
        }
        return (n < 0 ? "−" : "") + String(out.reversed())
    }
}
