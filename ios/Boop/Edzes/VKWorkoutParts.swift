import SwiftUI
import BoopCore
import BoopDesign

// MARK: - The workout flow's pieces in the Világos look (S6 step 10a, mezo-r36n9.288.10)

// Eligazítás, the player, the closing ceremony and their sheets were dressed in the Napkelte kit (`NKSetRow`,
// `NKRestBar`, `NKScale`…). The kit's own `VK*` pieces cover frames, scales and cards; what the training flow also
// needs — the set table, the rest countdown, the set strip, the mission card — lives here, built from the same
// tokens. Behaviour is the old pieces' behaviour; only the dress is new.

/// Gold stays the record's alone (owner rule from the Napkelte player, kept in the new look).
let vkGold = Color(red: 0.95, green: 0.79, blue: 0.30)         // #F2C94C

/// SF Symbol for a glyph name the old screens used (`vkSymbol` covers the shared ones; the training flow adds its own).
func vkWSymbol(_ glyph: String) -> String {
    let base = glyph.split(separator: "-").first.map(String.init) ?? glyph
    switch base {
    case "bolt": return "bolt.fill"
    case "chart": return "chart.line.uptrend.xyaxis"
    case "medal": return "medal.fill"
    case "repeat": return "arrow.triangle.2.circlepath"
    case "camera": return "camera.fill"
    case "plus": return "plus"
    case "flame": return "flame.fill"
    case "shoe": return "figure.walk"
    case "scale": return "minus"
    case "clock": return "clock.fill"
    case "moon": return "forward.end.fill"
    case "star": return "star.fill"
    case "book": return "note.text"
    case "spark": return "sparkles"
    case "dumbbell": return "dumbbell.fill"
    default: return vkSymbol(glyph)
    }
}

/// A glyph as an SF Symbol: the old `NKGlyph(name, colour, size:)` call shape, so call sites change by one word.
struct VKWGlyph: View {
    let name: String
    let color: Color
    let size: CGFloat
    init(_ name: String, _ color: Color, size: CGFloat) { self.name = name; self.color = color; self.size = size }
    var body: some View {
        edzesIcon(vkWSymbol(name), hue: color, size: size * 0.92)
    }
}

extension View {
    /// A card behind this group, `h` / `v` points past its frame — never a layout change (decision #129: no control
    /// moves). Same contract as `workoutCard`, new fill.
    func vkWorkoutCard(_ tone: WorkoutCardTone = .card, h: CGFloat = 10, v: CGFloat = 8, hue: Hue? = nil) -> some View {
        background {
            Group {
                if tone == .quiet {
                    RoundedRectangle(cornerRadius: VK.cardRadius, style: .continuous).fill(VK.fg.opacity(0.04))
                        .overlay(RoundedRectangle(cornerRadius: VK.cardRadius, style: .continuous).strokeBorder(VK.hairline))
                } else {
                    VKGlass()
                }
            }
            .padding(.horizontal, -h).padding(.vertical, -v)
            .accessibilityHidden(true)
        }
    }

    /// A quiet panel inside a card (a field, a note, a row): no second glass on glass.
    func vkInner(radius: CGFloat = 18) -> some View {
        background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(VK.fg.opacity(0.06)))
    }
}

// MARK: The rest countdown

/// The rest: the time big, and a bar that drains under it (a bar, never a ring — the owner's rule for this screen).
/// Under ten seconds the numbers warm up.
struct VKRestBar: View {
    let remaining: TimeInterval
    let total: TimeInterval
    let hue: Hue
    @ScaledMetric(relativeTo: .largeTitle) private var big: CGFloat = 64

    private var soon: Bool { remaining <= 10 }
    private var level: Double { total > 0 ? min(1, max(0, remaining / total)) : 0 }
    private var clock: String {
        let s = Int(max(0, remaining.rounded()))
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    var body: some View {
        VStack(spacing: 8) {
            Text("Pihenő").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
            Text(clock)
                .font(.system(size: big, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(soon ? VK.terheles2 : VK.ink)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .contentTransition(.numericText(countsDown: true))
            VKTickBar(fraction: level, hue: soon ? VK.terheles2 : VK.terheles).frame(height: 30)   // the step counter's equalizer (owner 2026-12-08)
                .animation(.linear(duration: 1), value: level)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Pihenő, \(Int(max(0, remaining))) másodperc van hátra")
    }
}

// MARK: The strip across the player's top

/// Every set of the workout as one tick, grouped by exercise (the data type is the old strip's).
struct VKSetStrip: View {
    let groups: [NKSetStrip.Group]
    let hue: Hue
    init(_ groups: [NKSetStrip.Group], hue: Hue) { self.groups = groups; self.hue = hue }

    var body: some View {
        HStack(spacing: 7) {
            ForEach(groups) { group in
                HStack(spacing: 2) {
                    ForEach(0..<max(1, group.sets), id: \.self) { i in
                        Capsule().fill(colour(group, i)).frame(height: 4)
                    }
                }
                .frame(maxWidth: .infinity)
                .layoutPriority(Double(max(1, group.sets)))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }

    private func colour(_ group: NKSetStrip.Group, _ i: Int) -> Color {
        if group.skipped { return VK.fg.opacity(0.07) }
        if group.records.contains(i) { return vkGold }
        if i < group.done { return VK.terheles }
        if group.current == i { return VK.fg.opacity(0.55) }
        return VK.fg.opacity(0.14)
    }

    private var label: String {
        let done = groups.filter { !$0.skipped }.reduce(0) { $0 + $1.done }
        let total = groups.filter { !$0.skipped }.reduce(0) { $0 + $1.sets }
        return "\(done) / \(total) szett kész"
    }
}

// MARK: The set table

/// How one set turned out against the plan; the same small vocabulary as the old `NKSetMark`.
enum VKSetMark: Equatable {
    case record, above, onTarget, below, planned, now

    var tint: Color {
        switch self {
        case .record: vkGold
        case .above, .onTarget: VK.better
        case .below: VK.worse
        case .planned, .now: VK.fg.opacity(0.3)
        }
    }
    var arrow: String? {
        switch self {
        case .above, .onTarget: "arrow.up.right"
        case .below: "arrow.down.right"
        case .record, .planned, .now: nil
        }
    }
    var word: String {
        switch self {
        case .record: "rekord"
        case .above: "terv fölött"
        case .onTarget: "terv szerint"
        case .below: "terv alatt"
        case .planned: "hátra"
        case .now: "most"
        }
    }
    var spoken: String {
        switch self {
        case .record: "rekord"
        case .above: "a terv fölött"
        case .onTarget: "a terv szerint"
        case .below: "a terv alatt"
        case .planned: "még hátra"
        case .now: "most jön"
        }
    }
}

/// The player's set table: a head line and one row per set, the values in their own cells.
struct VKSetTable<Row: View>: View {
    let hue: Hue
    let rows: Row
    init(hue: Hue, @ViewBuilder rows: () -> Row) { self.hue = hue; self.rows = rows() }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                head("#", width: VKSetRow.indexWidth, align: .center)
                head("Kg", align: .center)
                head("Ism.", width: VKSetRow.repsWidth)
                head("Tart.", width: VKSetRow.reserveWidth)
                head("", width: VKSetRow.verdictWidth, align: .trailing)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 7)
            VStack(spacing: 6) { rows }
        }
    }

    private func head(_ text: String, width: CGFloat? = nil, align: Alignment = .leading) -> some View {
        Text(text).font(.caption2.weight(.semibold)).foregroundStyle(VK.ink3)
            .frame(width: width, alignment: align)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: align)
            .accessibilityHidden(true)
    }
}

struct VKSetRow: View {
    static let indexWidth: CGFloat = 28
    static let repsWidth: CGFloat = 46
    static let reserveWidth: CGFloat = 50
    static let verdictWidth: CGFloat = 100

    let index: Int
    let kg: String
    let reps: String
    let reserve: String
    let mark: VKSetMark
    let hue: Hue
    /// A technique (special) set: violet wash and a spark (owner 2026-12-08).
    var special: Bool = false
    let onTap: (@MainActor @Sendable () -> Void)?

    init(index: Int, kg: String, reps: String, reserve: String = "–", mark: VKSetMark, hue: Hue, special: Bool = false,
         onTap: (@MainActor @Sendable () -> Void)? = nil) {
        self.index = index; self.kg = kg; self.reps = reps; self.reserve = reserve
        self.mark = mark; self.hue = hue; self.special = special; self.onTap = onTap
    }

    /// The wash from the row's leading edge (§12.2 tint, 12–18 %).
    private var wash: Color? {
        if special && mark != .record { return vkSpecial }
        switch mark {
        case .now: return VK.terheles
        case .record: return vkGold
        case .above, .onTarget: return VK.better
        case .below: return VK.worse
        case .planned: return nil
        }
    }

    private var waiting: Bool { mark == .planned }
    private var live: Bool { mark == .now }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let row = HStack(spacing: 0) {
            Text("\(index)")
                .font(.footnote.weight(.semibold)).monospacedDigit()
                .foregroundStyle(live ? VK.onHue : waiting ? VK.ink3 : VK.ink2)
                .frame(width: Self.indexWidth - 6, height: 24)
                .background(Capsule().fill(live ? AnyShapeStyle(VK.terheles) : AnyShapeStyle(VK.fg.opacity(0.08))))
                .frame(width: Self.indexWidth)
            cell(kg, font: .headline).frame(maxWidth: .infinity, alignment: .center)
            divider
            cell(reps, font: .body).frame(width: Self.repsWidth, alignment: .center)
            divider
            cell(reserve, font: .subheadline, dim: true).frame(width: Self.reserveWidth, alignment: .center)
            verdict.frame(width: Self.verdictWidth, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 48)
        .frame(maxWidth: .infinity)
        .background {
            ZStack {
                if waiting {
                    shape.fill(VK.fg.opacity(0.035)).overlay(shape.strokeBorder(VK.hairline, lineWidth: 1))
                } else {
                    VKGlass(radius: 16)
                }
                if let wash {
                    shape.fill(RadialGradient(colors: [wash.opacity(live ? 0.30 : 0.16), wash.opacity(0)],
                                              center: .leading, startRadius: 0, endRadius: 260))
                }
                if live { shape.strokeBorder(VK.terheles.opacity(0.7), lineWidth: 1.2) }
                if special && waiting { shape.strokeBorder(vkSpecial.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [4, 3])) }
            }
        }
        .contentShape(shape)

        Group {
            if let onTap { Button(action: onTap) { row }.buttonStyle(.plain) } else { row }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(index). szett, \(kg) kiló, \(reps) ismétlés, \(reserve) tartalék, \(mark.spoken)")
        .accessibilityAddTraits(onTap == nil ? [] : .isButton)
        .accessibilityHint(onTap == nil ? "" : "Javítom")
    }

    private var divider: some View {
        Rectangle().fill(VK.hairline).frame(width: 1, height: 20).padding(.horizontal, 2)
    }

    private func cell(_ text: String, font: Font, dim: Bool = false) -> some View {
        Text(text).font(font.weight(.semibold)).monospacedDigit()
            .foregroundStyle(waiting ? VK.ink3 : dim ? VK.ink2 : VK.ink)
            .lineLimit(1).minimumScaleFactor(0.7)
    }

    @ViewBuilder private var verdict: some View {
        HStack(spacing: 5) {
            if mark == .record {
                edzesIcon("medal.fill", hue: vkGold, size: 13)
            } else if special && (mark == .now || mark == .planned) {
                edzesIcon("sparkles", hue: vkSpecial, size: 12)
            } else if mark == .above || mark == .onTarget {
                edzesIcon("checkmark.circle.fill", hue: VK.better, size: 12)
            } else if let arrow = mark.arrow {
                PCSymbol(arrow).font(.subheadline.weight(.bold)).foregroundStyle(mark.tint)
            }
            Text(mark.word).font(.caption2.weight(.semibold))
                .foregroundStyle(mark == .planned ? VK.ink3 : mark == .now ? VK.terheles2 : mark.tint)
                .lineLimit(1).minimumScaleFactor(0.8)
        }
    }
}

// MARK: The reserve stepper

/// A stepper on one line: label, minus, the number, plus. 44 pt buttons.
struct VKInlineStepper: View {
    let label: String
    let value: String
    let hue: Hue
    let onDown: @MainActor @Sendable () -> Void
    let onUp: @MainActor @Sendable () -> Void

    init(label: String, value: String, hue: Hue,
         onDown: @escaping @MainActor @Sendable () -> Void,
         onUp: @escaping @MainActor @Sendable () -> Void) {
        self.label = label; self.value = value; self.hue = hue; self.onDown = onDown; self.onUp = onUp
    }

    var body: some View {
        HStack(spacing: 10) {
            Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            button("minus", "Kevesebb", onDown)
            Text(value).font(.system(.title2, design: .rounded).weight(.semibold)).monospacedDigit()
                .foregroundStyle(VK.terheles2).frame(minWidth: 42)
                .contentTransition(.numericText())
            button("plus", "Több", onUp)
        }
        .padding(.horizontal, 14).padding(.vertical, 6)
        .background { VKGlass() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: onUp()
            case .decrement: onDown()
            default: break
            }
        }
    }

    private func button(_ symbol: String, _ label: String, _ action: @escaping @MainActor @Sendable () -> Void) -> some View {
        Button(action: action) {
            PCSymbol(symbol).font(.system(size: 15, weight: .bold)).foregroundStyle(VK.ink)
                .frame(width: 44, height: 44)
                .background(Circle().fill(VK.fg.opacity(0.1)))
        }
        .buttonStyle(.plain)
        .accessibilityHidden(true)
    }
}

// MARK: Small notes

/// A quiet „nincs adat" line (replaces `NKNoFreshData`).
struct VKWNote: View {
    let line: String
    init(_ line: String) { self.line = line }
    var body: some View {
        HStack(spacing: 10) {
            Text("–").font(.title2.weight(.semibold)).foregroundStyle(VK.ink3).accessibilityHidden(true)
            Text(line).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}

