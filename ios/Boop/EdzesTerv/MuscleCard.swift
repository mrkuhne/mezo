import SwiftUI
import BoopCore
import BoopDesign

// The editor's muscle card pieces (mezo-r36n9.288.28, spec 2026-12-08 §7.4, the approved spike): the whole body picture
// of the group, cropped by offset to a short strip, and the week row (H … V) whose lit days carry the set counts.
// The kit's `VKMuscleMark` stays untouched: the crop is this file's local wrapper.

/// Where on the body the group sits (0 top … 1 bottom), to centre the small picture. Keys are the coarse group keys;
/// the catalogue's own spellings (`back-wide`) are read too.
func muscleAnchor(_ key: String) -> CGFloat {
    switch key {
    case "back", "back-wide": 0.3
    case "chest", "chest-mid": 0.24
    case "shoulder", "shoulder-side": 0.2
    case "quad": 0.6
    // The groups the spike did not draw: placed on the same body so the strip never shows the wrong part.
    case "biceps", "triceps": 0.3
    case "glute": 0.5
    case "ham": 0.62
    case "calf": 0.82
    default: 0.4
    }
}

/// The whole body, the group lit, shifted so the group sits in a 92 pt strip.
struct MuscleBodyCrop: View {
    let muscle: String
    var body: some View {
        VKMuscleMark(muscles: [muscle], level: 1, first: VK.terheles, second: VK.terheles2, firstShare: 1)
            .frame(height: 250)
            .offset(y: (0.5 - muscleAnchor(muscle)) * 250)
            .frame(height: 92).frame(maxWidth: .infinity).clipped()
            .accessibilityHidden(true)
    }
}

/// The week as seven days; the ones that train the group are lit with their sets. `sets` is keyed by weekday (0 = Mon).
struct MuscleWeekRow: View {
    let sets: [Int: Int]
    private static let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
    private static let names = ["hétfő", "kedd", "szerda", "csütörtök", "péntek", "szombat", "vasárnap"]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<7, id: \.self) { d in
                let n = sets[d] ?? 0
                let on = n > 0
                VStack(spacing: 3) {
                    Text(Self.letters[d]).font(.caption2.weight(.semibold)).foregroundStyle(on ? VK.onHue : VK.ink3)
                        .lineLimit(1).minimumScaleFactor(0.7)
                    Text(on ? "\(n)" : "–").font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(on ? VK.onHue : VK.ink3.opacity(0.6))
                }
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(on ? AnyShapeStyle(VK.terheles) : AnyShapeStyle(VK.fg.opacity(0.05))))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(on ? "\(Self.names[d]): \(n) sorozat" : "\(Self.names[d]): nincs")
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}
