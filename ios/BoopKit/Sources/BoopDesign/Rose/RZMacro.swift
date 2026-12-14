import SwiftUI

/// The three macros, each with its own drawn glyph (owner 2026-12-14: „ne írjuk ki, hanem egyedi svg-ket”): a drumstick
/// for protein, a wheat ear for carbohydrate, an avocado for fat. Template SVGs in `Resources/Photos.xcassets`
/// (`rz-makro-*`), tinted by the caller; the name lives on only for VoiceOver.
public enum RZMacro: String, Sendable, CaseIterable, Identifiable {
    case feherje, szenhidrat, zsir
    public var id: String { rawValue }
    public var title: String {
        switch self { case .feherje: "Fehérje"; case .szenhidrat: "Szénhidrát"; case .zsir: "Zsír" }
    }
}

public struct RZMacroIcon: View {
    let macro: RZMacro
    var size: CGFloat
    var color: Color
    public init(_ macro: RZMacro, size: CGFloat = 22, color: Color = RZ.copperText) {
        self.macro = macro; self.size = size; self.color = color
    }
    public var body: some View {
        Image("rz-makro-\(macro.rawValue)", bundle: .module)
            .renderingMode(.template).resizable().scaledToFit()
            .frame(width: size, height: size)
            .foregroundStyle(color)
            .accessibilityLabel(macro.title)
    }
}
