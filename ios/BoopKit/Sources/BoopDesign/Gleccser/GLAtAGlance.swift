import SwiftUI

// The at-a-glance pieces (owner rules 2026-12-14, mezo-r36n9.430): a card is read from its graphic, not from
// sentences. Every screen uses these same few pieces, so they all speak one way: the aim colour (toward a goal =
// green, toward a limit = red), the sliced level, the topic mark, the icon + value cell, the macro icons.

// MARK: - Which way is good

/// Which way is good for a value. Never fixed by the screen: it comes from the data (a goal's direction, a limit,
/// a good range). The colour is where the fill ends; the start is always the page's own tint.
public enum GLAim: Equatable, Sendable {
    /// No judgement: the page's own tint.
    case none
    /// Something to reach: the fill runs toward green as it nears the goal (1.0 on the scale).
    case reach
    /// Something not to pass: the fill runs toward red as it nears and passes the limit (1.0 on the scale).
    case limit
    /// A good range on the 0…1 scale: inside it green, past its top red, under it the page tint warming to green.
    case band(ClosedRange<Double>)

    /// The colour the fill ends in at `value` (0…1, may run past 1).
    public func end(_ value: Double, tint: GLTint) -> Color {
        switch self {
        case .none:
            return tint.strong
        case .reach:
            return tint.strong.mix(with: GL.done, by: min(max(value, 0), 1))
        case .limit:
            return tint.strong.mix(with: GL.worse, by: min(max((value - 0.55) / 0.45, 0), 1))
        case .band(let b):
            if value > b.upperBound { return GL.worse }
            if value >= b.lowerBound { return GL.done }
            let t = b.lowerBound > 0 ? min(max(value / b.lowerBound, 0), 1) : 0
            return tint.strong.mix(with: GL.done, by: t * 0.45)
        }
    }

    /// The good range drawn faintly on the graphic, if the aim has one.
    public var range: ClosedRange<Double>? {
        if case .band(let b) = self { return b }
        return nil
    }
}

// MARK: - Sliced level

/// A level cut into slices — one per unit (a week of the block, a day of learning). Filled slices carry the tint;
/// the current one is a little brighter.
public struct GLSlices: View {
    let count: Int
    let filled: Int
    var current: Int?
    var tint: GLTint
    var height: CGFloat

    public init(count: Int, filled: Int, current: Int? = nil, tint: GLTint = .ma, height: CGFloat = 8) {
        self.count = max(count, 1); self.filled = filled; self.current = current; self.tint = tint; self.height = height
    }

    public var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<count, id: \.self) { i in
                Capsule()
                    .fill(i < filled ? AnyShapeStyle(tint.strong.opacity(i == current ? 1 : 0.78)) : AnyShapeStyle(GL.track))
                    .overlay(Capsule().strokeBorder(i == current ? GL.ink.opacity(0.55) : .clear, lineWidth: 1.2))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

// MARK: - Topic mark

/// What a mark is about. The mark is drawn only when the thing really asks for attention.
public enum GLTopic: Hashable, Sendable {
    case sleep, heart, food, training, sport, weight, day, breath, oxygen, temperature, steps, energy

    public var symbol: String {
        switch self {
        case .sleep: "moon.fill"
        case .heart: "heart.fill"
        case .food: "flame.fill"
        case .training: "dumbbell.fill"
        case .sport: "figure.run"
        case .weight: "scalemass.fill"
        case .day: "sun.max.fill"
        case .breath: "lungs.fill"
        case .oxygen: "drop.fill"
        case .temperature: "thermometer.medium"
        case .steps: "shoeprints.fill"
        case .energy: "bolt.fill"
        }
    }

    public var word: String {
        switch self {
        case .sleep: "alvás"
        case .heart: "pulzus"
        case .food: "étel"
        case .training: "edzés"
        case .sport: "sport"
        case .weight: "súly"
        case .day: "a nap"
        case .breath: "légzés"
        case .oxygen: "véroxigén"
        case .temperature: "hőmérséklet"
        case .steps: "lépés"
        case .energy: "energia"
        }
    }
}

/// A small sign shaped by its topic — a moon for sleep, a heart for the pulse, a flame for food, a dumbbell for
/// training. `alert` paints it amber (it asks for attention); otherwise it only says what a message is about.
public struct GLTopicMark: View {
    let topic: GLTopic
    var alert: Bool
    var size: CGFloat

    public init(_ topic: GLTopic, alert: Bool = true, size: CGFloat = 24) {
        self.topic = topic; self.alert = alert; self.size = size
    }

    public var body: some View {
        Image(systemName: topic.symbol)
            .font(.system(size: size * 0.48, weight: .semibold))
            .foregroundStyle(alert ? GL.amberText : GL.ink2)
            .frame(width: size, height: size)
            .background(Circle().fill(alert ? GL.amber.opacity(0.16) : GL.frostHigh))
            .overlay(Circle().strokeBorder(alert ? GL.amber.opacity(0.35) : GL.hairline, lineWidth: 1))
            .accessibilityLabel(topic.word)
    }
}

// MARK: - Icon + value cell

/// An icon and its value; the icon sits in a fixed-width column so rows of cells line up on one grid.
/// The word the icon stands for is the VoiceOver label.
public struct GLIconValue: View {
    let symbol: String
    let value: String
    var unit: String?
    let label: String
    var tint: Color
    var big: Bool

    public init(_ symbol: String, _ value: String, unit: String? = nil, label: String, tint: Color = GL.ink2, big: Bool = false) {
        self.symbol = symbol; self.value = value; self.unit = unit; self.label = label; self.tint = tint; self.big = big
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: big ? 15 : 12.5, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: big ? 22 : 18, alignment: .center)
            Text(value).font(big ? GLType.numberM : GLType.caption).monospacedDigit().foregroundStyle(GL.ink)
                .contentTransition(.numericText())
            if let unit { Text(unit).font(GLType.text(11.5, .semibold, relativeTo: .caption2)).foregroundStyle(GL.ink3) }
        }
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value)\(unit.map { " \($0)" } ?? "")")
    }
}

// MARK: - Macro icons

/// The three macros, one icon and one colour each — the same on every screen.
public enum GLMacro: CaseIterable, Sendable {
    case protein, carbs, fat

    public var symbol: String {
        switch self {
        case .protein: "fish.fill"
        case .carbs: "carrot.fill"
        case .fat: "drop.fill"
        }
    }

    public var color: Color {
        switch self {
        case .protein: GL.protein
        case .carbs: GL.carbs
        case .fat: GL.fat
        }
    }

    public var word: String {
        switch self {
        case .protein: "Fehérje"
        case .carbs: "Szénhidrát"
        case .fat: "Zsír"
        }
    }

    public var tint: GLTint { GLTint(strong: color, soft: color.opacity(0.55)) }
}

// MARK: - Collapsible sign

/// The quiet sign of a part that folds: + when closed, − when open (instead of an arrow).
public struct GLFoldSign: View {
    let open: Bool
    public init(open: Bool) { self.open = open }
    public var body: some View {
        Image(systemName: open ? "minus" : "plus")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(GL.ink3)
            .frame(width: 24, height: 24)
            .contentTransition(.symbolEffect(.replace))
            .accessibilityHidden(true)
    }
}
