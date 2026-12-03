import SwiftUI
import UIKit
import BoopDesign

// The drawings are written by `ios/tools/genfood.py`; `EtelLookTests` checks that every name has one.

/// The words that pick a drawing, the first match wins.
let etelFoodWords: [(art: String, words: [String])] = [
    ("palacsinta", ["palacsinta", "goffri"]), ("leves", ["leves", "ragu", "curry", "porkolt"]),
    ("salata", ["salata"]), ("hal", ["lazac", "hal", "tonhal", "rak"]), ("csirke", ["csirke", "pulyka", "hus", "marha", "sertes"]),
    ("teszta", ["teszta", "spagetti", "lasagne", "tortilla"]), ("tojas", ["tojas", "rantotta", "omlett"]),
    ("kasa", ["kasa", "zab", "granola", "chia", "puding"]), ("tejtermek", ["joghurt", "turo", "sajt", "kefir", "skyr"]),
    ("ital", ["turmix", "kave", "tea", "shake", "smoothie"]), ("magvak", ["mogyoro", "mandula", "dio", "mag"]),
    ("kenyer", ["kenyer", "pirit", "szendvics", "wrap"]), ("gyumolcs", ["gyumolcs", "alma", "banan", "bogyo"]),
]

/// Which drawing a dish wears: words in its name first, then what it is for.
func etelFoodArt(_ name: String, slot: String? = nil) -> String {
    let t = name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "hu_HU"))
    // A short word must start a word: "hal", "tea" and "mag" hide inside many others, and these only start alike.
    let alike = ["rakott", "magyar", "halloumi"]
    let parts = t.split(whereSeparator: { !$0.isLetter }).filter { p in !alike.contains { p.hasPrefix($0) } }
    func hit(_ part: Substring) -> String? {
        etelFoodWords.first { $0.words.contains { $0.count >= 5 ? part.contains($0) : part.hasPrefix($0) } }?.art
    }
    if slot == "drink" { return "ital" }
    // The noun carries the dish: "Csirkés tészta salátával" is pasta, "Túrós zabkása áfonyával" is porridge.
    let nouns = parts.filter { p in p.hasSuffix("leves") || !["s", "val", "vel", "al", "el"].contains { p.hasSuffix($0) } }
    for part in nouns + parts { if let h = hit(part) { return h } }
    return switch slot {
    case "breakfast": "kasa"
    case "lunch": "csirke"
    case "dinner": "salata"
    case "snack": "gyumolcs"
    default: "tanyer"
    }
}

/// A dish's picture: its photo in natural colour, or its drawing on the tone's tile.
struct EtelDish: View {
    var image: UIImage? = nil
    let art: String
    let tone: EtelTone
    var size: CGFloat = 64
    var quiet = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
        Group {
            if let image { Image(uiImage: image).resizable().scaledToFill() } else { EtelArtTile(art: art, tone: tone, scale: 0.8) }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .overlay(shape.stroke(.white.opacity(0.22), lineWidth: 1))
        .opacity(quiet ? 0.8 : 1)
        .accessibilityHidden(true)
    }
}

struct EtelArtTile: View {
    let art: String
    let tone: EtelTone
    /// How much of the shorter side the drawing takes.
    var scale: CGFloat = 0.8

    var body: some View {
        LinearGradient(colors: tone.tile, startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay {
                GeometryReader { g in
                    let side = min(g.size.width, g.size.height) * scale
                    Image("food-\(art)").resizable().scaledToFit().frame(width: side, height: side)
                        .position(x: g.size.width / 2, y: g.size.height / 2)
                }
            }
    }
}

/// A food group's drawing on its own colour.
struct EtelGroupTile: View {
    let category: String?
    var size: CGFloat = 60

    var body: some View {
        let g = EtelGroup.of(category)
        let shape = RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
        shape.fill(LinearGradient(colors: g.tile, startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay { Image("food-\(g.art)").resizable().scaledToFit().padding(size * 0.1) }
            .overlay(shape.stroke(.white.opacity(0.22), lineWidth: 1))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
