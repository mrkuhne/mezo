import SwiftUI

/// **A muscle group on a small body** (owner 2026-12-07: „izomcsoporthoz kicsiben a muscle map képet, színezni naranccsal
/// és kékkel"). One side of the body — the one carrying more of the group — with the group's shapes lit and split in
/// two colours by share (e.g. gym orange over sport blue), the rest a faint outline. Strength sets the opacity.
/// Same artwork and shape table as `NKBodyMap`; anything that cannot be placed stays dark, never guessed.
public struct VKMuscleMark: View {
    let muscles: [String]
    let level: Double
    let first: Color
    let second: Color
    let firstShare: Double

    /// `muscles` are body-map tokens or legacy keys; `firstShare` 0…1 is how much of the fill is `first` (from the top).
    public init(muscles: [String], level: Double, first: Color, second: Color, firstShare: Double) {
        self.muscles = muscles; self.level = max(0, min(1, level)); self.first = first; self.second = second
        self.firstShare = max(0, min(1, firstShare))
    }

    private var side: NKBodyView {
        let shapes = muscles.flatMap { NKBodyMapShapes.shapes(for: $0) }
        let back = shapes.filter { $0.0 == .back }.count
        return back > shapes.count - back ? .back : .front
    }

    public var body: some View {
        let view = side
        let lit = Set(muscles.flatMap { NKBodyMapShapes.shapes(for: $0) }.filter { $0.0 == view }.map(\.1))
        let box = NKBodyPaths.viewBox(view)
        let alpha = 0.35 + 0.65 * level
        Canvas { context, size in
            let scale = min(size.width / box.width, size.height / box.height)
            let dx = (size.width - box.width * scale) / 2 - box.minX * scale
            let dy = (size.height - box.height * scale) / 2 - box.minY * scale
            let transform = CGAffineTransform(translationX: dx, y: dy).scaledBy(x: scale, y: scale)
            var litPath = Path()
            for (slug, parsed) in NKBodyPaths.shapes(view) {
                let path = parsed.applying(transform)
                if lit.contains(slug) { litPath.addPath(path) } else { context.fill(path, with: .color(.white.opacity(0.10))) }
            }
            guard !litPath.isEmpty else { return }
            let r = litPath.boundingRect
            let cut = firstShare
            context.fill(litPath, with: .linearGradient(
                Gradient(stops: [.init(color: first.opacity(alpha), location: 0),
                                 .init(color: first.opacity(alpha), location: cut),
                                 .init(color: second.opacity(alpha), location: cut),
                                 .init(color: second.opacity(alpha), location: 1)]),
                startPoint: CGPoint(x: r.midX, y: r.minY), endPoint: CGPoint(x: r.midX, y: r.maxY)))
        }
        .aspectRatio(box.width / box.height, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
