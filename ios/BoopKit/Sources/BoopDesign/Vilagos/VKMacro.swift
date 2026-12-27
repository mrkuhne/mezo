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
        Image(macro.art).resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true)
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
