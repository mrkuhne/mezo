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
    let crop: Bool

    /// `muscles` are body-map tokens or legacy keys; `firstShare` 0…1 is how much of the fill is `first` (from the top).
    /// `crop` zooms onto the group with a little of its neighbours around it (owner 2026-12-07: only the relevant part).
    public init(muscles: [String], level: Double, first: Color, second: Color, firstShare: Double, crop: Bool = false) {
        self.muscles = muscles; self.level = max(0, min(1, level)); self.first = first; self.second = second
        self.firstShare = max(0, min(1, firstShare)); self.crop = crop
    }

    /// The square of the view box around the lit shapes, with a margin; the whole box when nothing is lit or not cropping.
    private func region(_ view: NKBodyView, lit: Set<String>) -> CGRect {
        let box = NKBodyPaths.viewBox(view)
        guard crop else { return box }
        var bounds = NKBodyPaths.shapes(view).filter { lit.contains($0.slug) }.map { $0.path.boundingRect }
        // A group spread over both arms or shoulders would shrink to nothing: show one side then.
        if let all = bounds.first.map({ bounds.dropFirst().reduce($0) { $0.union($1) } }), all.width > box.width * 0.5 {
            let left = bounds.filter { $0.midX < box.midX }
            if !left.isEmpty { bounds = left }
        }
        guard var r = bounds.first else { return box }
        for b in bounds.dropFirst() { r = r.union(b) }
        // One shape may hold both arms: keep its left half then.
        if r.width > box.width * 0.5 { r = CGRect(x: r.minX, y: r.minY, width: r.width * 0.32, height: r.height) }
        let side = max(r.width, r.height) * 1.45
        return CGRect(x: r.midX - side / 2, y: r.midY - side / 2, width: side, height: side)
    }

    private var side: NKBodyView {
        let shapes = muscles.flatMap { NKBodyMapShapes.shapes(for: $0) }
        let back = shapes.filter { $0.0 == .back }.count
        return back > shapes.count - back ? .back : .front
    }

    public var body: some View {
        let view = side
        let lit = Set(muscles.flatMap { NKBodyMapShapes.shapes(for: $0) }.filter { $0.0 == view }.map(\.1))
        let box = region(view, lit: lit)
        let alpha = 0.35 + 0.65 * level
        Canvas { context, size in
            context.clip(to: Path(CGRect(origin: .zero, size: size)))
            let scale = min(size.width / box.width, size.height / box.height)
            let dx = (size.width - box.width * scale) / 2 - box.minX * scale
            let dy = (size.height - box.height * scale) / 2 - box.minY * scale
            let transform = CGAffineTransform(translationX: dx, y: dy).scaledBy(x: scale, y: scale)
            var litPath = Path()
            for (slug, parsed) in NKBodyPaths.shapes(view) {
                let path = parsed.applying(transform)
                if lit.contains(slug) { litPath.addPath(path) } else { context.fill(path, with: .color(.white.opacity(crop ? 0.16 : 0.10))) }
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
