import SwiftUI
import BoopDesign

// Round 3/b (owner, 2026-12-14): „a custom ikonokat cseréljük le … a csatolt képhez passzoló ikonokra” — the
// colourful painted 3D pictures (red target, purple moon, orange dumbbell…) are replaced on the Atrium pages by the
// reference's own icons: raised rounded squares, sage with a white line glyph or ivory with a sage glyph, a glossy
// top, a lit rim and a visible thickness. Baseline (`-atrium NO`) keeps the pictures.

/// One of the reference's 3D app-icon tiles.
struct ATIconTile: View {
    let symbol: String
    var sage = true
    var size: CGFloat = 52

    var body: some View {
        let r = size * 0.27
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous)
        ZStack {
            // the tile's thickness, seen below the face
            shape.fill(sage ? Color(hex: 0x56694F) : Color(hex: 0xCFC6B6))
                .offset(y: max(1.5, size * 0.055))
            shape.fill(LinearGradient(colors: sage ? [Color(hex: 0x97AB8F), Color(hex: 0x6E8667)]
                                                   : [Color(hex: 0xFFFDF8), Color(hex: 0xECE5D9)],
                                      startPoint: .top, endPoint: .bottom))
            // the gloss on the upper half
            shape.inset(by: size * 0.03)
                .fill(LinearGradient(colors: [.white.opacity(sage ? 0.38 : 0.85), .white.opacity(0)],
                                     startPoint: .top, endPoint: .center))
            shape.strokeBorder(LinearGradient(colors: [.white.opacity(sage ? 0.75 : 1), .white.opacity(sage ? 0.12 : 0.4)],
                                              startPoint: .top, endPoint: .bottom), lineWidth: max(0.8, size * 0.02))
            Image(systemName: symbol)
                .font(.system(size: size * 0.42, weight: sage ? .light : .regular))
                .foregroundStyle(sage ? Color.white : Color(hex: 0x5C6C55))
                .shadow(color: .black.opacity(sage ? 0.18 : 0.06), radius: 0.5, y: 0.5)
        }
        .frame(width: size, height: size)
        .compositingGroup()
        .shadow(color: Color(hex: 0x4A3E28).opacity(0.24), radius: size * 0.09, y: size * 0.07)
        .accessibilityHidden(true)
    }
}

/// Drop-in for `Image("kaja-…").resizable().scaledToFit()` — the kit's `VKArt` (round 3/c moved the mapping there).
typealias ATArt = VKPicture

/// The demo's contrast slider (owner: „tudsz csinálni kontrast slidert hogy megnézzük hogy jobb?”): one value from
/// 0 (round 3 as shown) to 1, read live by every glass block and the room photo. Shown while `atriumContrastSlider`
/// is on (set on the simulator for the review).
struct ATContrastSlider: View {
    @AppStorage("atriumContrast") private var contrast: Double = 0.62
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "circle.lefthalf.filled").font(.system(size: 15, weight: .semibold)).foregroundStyle(AT.ink2)
            Slider(value: $contrast, in: 0...1).tint(AT.sageDeep)
            Text("\(Int((contrast * 100).rounded()))").font(.system(size: 13, weight: .semibold)).monospacedDigit()
                .foregroundStyle(AT.ink2).frame(width: 30, alignment: .trailing)
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
        .background { Color.clear.atSlab(Capsule(), lift: 0.4) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Kontraszt")
    }
}
