import SwiftUI
import BoopCore
import BoopDesign

/// Which of an answer's icons was opened (the fourth, „Szakértők”, decision #222).
enum ChatDetail: String, Identifiable {
    case sources, memories, facts, council
    var id: String { rawValue }
}

/// What lies behind one icon of an answer (owner 2026-12-09, mezo-r36n9.318): a nearly full-screen card over the
/// blurred chat. Since mezo-r36n9.360 (owner 2026-12-10: „nagyon béna és lista az egész”) every sheet opens on a hero
/// graphic — the topic donut, the look-up path, the experts' faces, the memory timeline — and tinted cards that show
/// a few lines each; a long group (a week's plan, a recipe) opens on its own page inside the card.
enum ChatDetailSheet {

// MARK: - Facts: the topic donut, then one tinted card per topic

    nonisolated static func topicIcon(_ key: String) -> String {
        switch key {
        case "health": "heart.fill"; case "train": "dumbbell.fill"; case "fuel": "fork.knife"; case "life": "leaf.fill"
        default: "sparkles"
        }
    }

    static func topicHue(_ key: String) -> Color {
        switch key {
        case "health": VK.worse; case "train": VK.terheles; case "fuel": VKHue.kaja.strong; case "life": VK.regen
        default: VK.alvas2
        }
    }

}

// MARK: - Pieces

/// A long group on its own page inside the detail card: a tinted hero, then a week's days as a carousel, a recipe's
/// parts as cards, a topic's facts as tiles. *Vissza* returns.
enum ChatDetailPageView {

    /// „Elkészítés”, „Lépések”: the lines are steps, numbered.
    static func isSteps(_ title: String) -> Bool {
        let t = title.lowercased()
        return t.contains("elkészítés") || t.contains("lépés")
    }
}

/// Lays its children left to right and wraps them.
struct ChatFlow: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(proposal.width ?? .infinity, subviews)
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0,
                      height: rows.reduce(0) { $0 + $1.height } + CGFloat(max(0, rows.count - 1)) * spacing)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(bounds.width, subviews) {
            var x = bounds.minX
            for i in row.items {
                let s = Self.measure(subviews[i], bounds.width)
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: s.width, height: nil))
                x += s.width + spacing
            }
            y += row.height + spacing
        }
    }

    /// A chip wider than the row is offered the row's width, so its own line limit truncates it.
    static func measure(_ v: LayoutSubview, _ width: CGFloat) -> CGSize {
        let natural = v.sizeThatFits(.unspecified)
        guard width.isFinite, natural.width > width else { return natural }
        return v.sizeThatFits(ProposedViewSize(width: width, height: nil))
    }

    private func arrange(_ width: CGFloat, _ subviews: Subviews) -> [(items: [Int], width: CGFloat, height: CGFloat)] {
        var rows: [(items: [Int], width: CGFloat, height: CGFloat)] = []
        var current: (items: [Int], width: CGFloat, height: CGFloat) = ([], 0, 0)
        for i in subviews.indices {
            let s = Self.measure(subviews[i], width)
            let w = s.width
            if !current.items.isEmpty && current.width + spacing + w > width {
                rows.append(current); current = ([], 0, 0)
            }
            current.width += (current.items.isEmpty ? 0 : spacing) + w
            current.height = max(current.height, s.height)
            current.items.append(i)
        }
        if !current.items.isEmpty { rows.append(current) }
        return rows
    }
}

