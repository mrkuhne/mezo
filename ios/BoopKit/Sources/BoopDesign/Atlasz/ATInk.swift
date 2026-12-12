import SwiftUI
#if canImport(UIKit)
import UIKit

// The generated graphite artwork (creative-lab round 1) in the form the app uses it: one-channel „ink maps" (ink
// light on black). The brightness becomes transparency and the shape is filled with any colour, so one file is
// graphite on a mineral card, chalk on a deep card, or a tint.
@MainActor
public enum ATInkStore {
    private static var cache: [String: UIImage] = [:]
    public static func image(_ name: String) -> UIImage? {
        if let hit = cache[name] { return hit }
        // the library's stills are stored as `ink-<name>.heic`; the paper grain under its own name
        let url = Bundle.module.url(forResource: "ink-" + name, withExtension: "heic")
            ?? Bundle.module.url(forResource: name, withExtension: "heic")
            ?? Bundle.module.url(forResource: "ink-" + name, withExtension: "heic", subdirectory: "Atlasz")
        guard let url, let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache[name] = image
        return image
    }
}

/// A generated still drawn in one colour. Decorative: hidden from VoiceOver.
public struct ATInkArt: View {
    let name: String
    var color: Color
    var fill: Bool
    var alignment: Alignment
    public init(_ name: String, color: Color, fill: Bool = true, alignment: Alignment = .center) {
        self.name = name; self.color = color; self.fill = fill; self.alignment = alignment
    }
    public var body: some View {
        if let image = ATInkStore.image(name) {
            Rectangle()
                .fill(color)
                .mask(alignment: alignment) {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: fill ? .fill : .fit)
                        .luminanceToAlpha()
                }
                .clipped()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// The paper's grain, tiled very faintly over a ground.
public struct ATPaperGrain: View {
    var strength: Double
    public init(strength: Double = 0.06) { self.strength = strength }
    public var body: some View {
        if let image = ATInkStore.image("tex-paper") {
            Rectangle()
                .fill(AT.ink.opacity(strength))
                .mask { Image(uiImage: image).resizable(resizingMode: .tile).luminanceToAlpha() }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
#endif
