import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the running workout's own parts (Átépítés 18 · Edzés közben, `mezo-r36n9.421.40`).
//
// A re-skin, not a redesign (owner, 2026-12-21: „itt nagyon jó már a megévő design és UX, csak az kell hogy stílúsában
// hozzuk a mostanival egy szintre"): every part below draws what its Világos twin in `Edzes/VKWorkoutParts.swift` and
// `Edzes/PlayerTechnique.swift` draws, in the same place and the same order, on Porcelán's surfaces. The maths is the
// twins' own (`VKScale.snap`, `vkTicksOn`, `PartialsWheel.count`), so both looks step and count the same way.
// Deliberately without the character during the sets (`kanon.md` §6); the rest keeps the scene it already had.

/// The player's colours: the Edzés page's rose, the record's gold, the small good / bad marks.
enum PKozben {
    static let hue = PCHue.load
    /// Gold stays the record's alone, as in today's player; the clay medal carries the meaning.
    static let gold = PC.carbs
    static let goldText = PCHue.food.text
    /// A technique (special) set: the page's own rose and the clay spark, no foreign hue.
    static let special = PC.load
}

// MARK: - Cards

extension View {
    /// A white raised card around a group of the player (the old `vkWorkoutCard`); `lead` glazes it in the rose, once a screen.
    func pkCard(lead: Bool = false, padding: CGFloat = 16) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { PCRaised(radius: 26, tint: lead ? PKozben.hue : nil) }
    }

    /// A read-only panel inside a card (the old `vkInner`): pressed into the table.
    func pkWell(radius: CGFloat = 18) -> some View {
        background { PCPressed(radius: radius) }
    }
}

/// A big capsule action of the player (56 pt): the filled one in the action colour, the quiet one raised white.
struct PKozbenButton: View {
    let title: String
    var symbol: String?
    var trailing: String?
    var primary = true
    var height: CGFloat = 56
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let symbol { PCSymbol(symbol).font(.subheadline.weight(.bold)).accessibilityHidden(true) }
                Text(title).font(.system(.body, design: .rounded).weight(.semibold))
                    .lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.center)
                if let trailing { PCSymbol(trailing).font(.subheadline.weight(.bold)).accessibilityHidden(true) }
            }
            .foregroundStyle(primary ? PC.onAction : PC.actionText)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: height)
            .background {
                if primary {
                    Capsule().fill(LinearGradient(colors: [PC.actionGlow, PC.action], startPoint: .top, endPoint: .bottom))
                        .overlay(Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0)],
                                                                       startPoint: .top, endPoint: .center), lineWidth: 1))
                        .shadow(color: PC.action.opacity(0.32), radius: 12, x: 0, y: 7)
                } else {
                    PCRaised(radius: height / 2)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(PCPress())
    }
}

// MARK: - The strip across the top

/// Every set of the workout as one tick, grouped by exercise (`VKSetStrip`'s data and label).
struct PKozbenStrip: View {
    let groups: [NKSetStrip.Group]

    var body: some View {
        HStack(spacing: 7) {
            ForEach(groups) { group in
                HStack(spacing: 2) {
                    ForEach(0..<max(1, group.sets), id: \.self) { i in
                        Capsule().fill(colour(group, i)).frame(height: 5)
                    }
                }
                .frame(maxWidth: .infinity)
                .layoutPriority(Double(max(1, group.sets)))
            }
        }
        .padding(3)
        .background { Capsule().fill(PCSkin.edzes.well) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }

    private func colour(_ group: NKSetStrip.Group, _ i: Int) -> Color {
        if group.skipped { return PC.ink3.opacity(0.10) }
        if group.records.contains(i) { return PKozben.gold }
        if i < group.done { return PKozben.hue.strong }
        if group.current == i { return PKozben.hue.strong.opacity(0.45) }
        return PC.ink3.opacity(0.18)
    }

    private var label: String {
        let done = groups.filter { !$0.skipped }.reduce(0) { $0 + $1.done }
        let total = groups.filter { !$0.skipped }.reduce(0) { $0 + $1.sets }
        return "\(done) / \(total) szett kész"
    }
}

// MARK: - The number set by a ruler

/// `PCScale` with the player's extras that `VKScale` has: the label over it with the small word of where the number came
/// from („terv", „előző"; it also quiets the number), and the plan marked on the ruler (the ticks between the plan and
/// the value half-lit, a dot under the neighbour that lies towards the plan). Drag, tap a neighbour, or tap the number to
/// type; VoiceOver adjusts by a swipe.
struct PKozbenScale: View {
    let label: String
    let value: Double
    let step: Double
    let range: ClosedRange<Double>
    var tag: String? = nil
    var plan: Double? = nil
    let format: (Double) -> String
    let onChange: @MainActor @Sendable (Double) -> Void
    var onSet: (@MainActor @Sendable (String) -> Void)? = nil

    @State private var dragStart: Double?
    @State private var draft = ""
    @FocusState private var editing: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Neighbours on each side of the number: the player shows one (owner, 2026-12-21); nil counts by width.
    var neighbours: Int? = 1
    var numberSize: CGFloat = 34

    private var pxPerStep: CGFloat { step < 1 ? 9 : 12 }
    private var majorEvery: Int { step < 1 ? 10 : 5 }
    private var hue: PCHue { PKozben.hue }

    var body: some View {
        VStack(spacing: 8) {
            Text(label).font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                .lineLimit(1).minimumScaleFactor(0.7)

            GeometryReader { g in
                // Counted on the card's width, as `VKScale` counts it (it has no well inside), so both looks show as many
                // faint steps on the same phone.
                let count = neighbours ?? VKScale.neighbourCount(width: g.size.width + 16, accessibility: typeSize.isAccessibilitySize)
                let around = VKScale.neighbours(of: VKScale.snap(value, step: step, range: range), step: step, range: range, count: count)
                HStack(spacing: 0) {
                    ForEach(0..<count, id: \.self) { i in
                        neighbour(around[i], far: count - i > 1, towardPlan: i == count - 1 && (plan.map { $0 < value } ?? false))
                    }
                    number(room: g.size.width - CGFloat(count) * 2 * (neighbours == 1 ? 28 : 36)).frame(minWidth: 0, maxWidth: .infinity)
                    ForEach(0..<count, id: \.self) { i in
                        neighbour(around[count + i], far: i > 0, towardPlan: i == 0 && (plan.map { $0 > value } ?? false))
                    }
                }
                .frame(width: g.size.width, height: g.size.height)
            }
            .frame(height: numberSize * 1.2 + 10)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .background { PCPressed(radius: 18) }
            .contentShape(Rectangle())
            .highPriorityGesture(drag)

            ruler
                .frame(height: 22)
                .padding(.horizontal, 6)
                .contentShape(Rectangle())
                .highPriorityGesture(drag)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 8).padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background { PCRaised(radius: 24) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(label): \(format(value))" + (tag.map { ", \($0)" } ?? ""))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: commit(value + step)
            case .decrement: commit(value - step)
            default: break
            }
        }
    }

    @ViewBuilder private func number(room: CGFloat) -> some View {
        let ink = editing ? PC.actionText : (tag == nil ? hue.text : PC.ink2)
        if let onSet {
            TextField("", text: $draft)
                .keyboardType(step < 1 ? .decimalPad : .numberPad)
                .multilineTextAlignment(.center)
                .focused($editing)
                .font(PCFont.number(fitted(draft, room: room), .semibold, relativeTo: .largeTitle))
                .foregroundStyle(ink)
                .lineLimit(1).minimumScaleFactor(0.6)
                .accessibilityLabel("\(label), beírható")
                .onAppear { draft = format(value) }
                .onChange(of: value) { if !editing { draft = format(value) } }
                .onChange(of: editing) { _, now in if now { draft = format(value) } else { onSet(draft); draft = format(value) } }
                .toolbar {
                    if editing {
                        ToolbarItemGroup(placement: .keyboard) {
                            Spacer()
                            Button("Kész") { editing = false }
                        }
                    }
                }
        } else {
            Text(format(value))
                .font(PCFont.number(fitted(format(value), room: room), .semibold, relativeTo: .largeTitle)).foregroundStyle(ink)
                .contentTransition(.numericText())
                .lineLimit(1).minimumScaleFactor(0.6)
        }
    }

    /// A text field does not shrink to fit, so a long number („12,5", „102,5") gets a smaller face up front, sized to the room it has (a digit is about 0.6 of the face): „102,5" on the smallest phone still fits.
    private func fitted(_ text: String, room: CGFloat) -> CGFloat {
        let count = CGFloat(max(text.count, 1))
        return max(12, min(numberSize * min(1, 2.6 / count), room / (count * 0.6)))
    }

    @ViewBuilder private func neighbour(_ v: Double?, far: Bool, towardPlan: Bool) -> some View {
        Button { if let v { commit(v) } } label: {
            VStack(spacing: 3) {
                Text(v.map(format) ?? " ")
                    .font(PCFont.number(numberSize * (far ? 0.32 : 0.42), .semibold, relativeTo: .title3))
                    .foregroundStyle(PC.ink3.opacity(far ? 0.45 : 0.8))
                    .lineLimit(1).minimumScaleFactor(0.5)
                Circle().fill(hue.strong).frame(width: 4, height: 4).opacity(towardPlan && v != nil ? 0.9 : 0)
            }
            .frame(width: far ? 26 : (neighbours == 1 ? 28 : 36)).frame(maxHeight: .infinity).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(v == nil)
        .accessibilityHidden(true)
    }

    private var ruler: some View {
        Canvas { ctx, size in
            let mid = size.width / 2
            let half = Int(mid / pxPerStep) + 1
            let at = Int((value / step).rounded())
            let planK = plan.map { Int(($0 / step).rounded()) }
            for k in (at - half)...(at + half) {
                let v = Double(k) * step
                guard range.contains(v) || abs(v - range.lowerBound) < step / 2 || abs(v - range.upperBound) < step / 2
                else { continue }
                let x = mid + CGFloat((v - value) / step) * pxPerStep
                let major = k % majorEvery == 0
                let current = k == at
                let between = planK.map { k != at && (min($0, at)...max($0, at)).contains(k) } ?? false
                let h: CGFloat = current ? size.height : (major ? size.height * 0.7 : size.height * 0.45)
                let w: CGFloat = current ? 3.6 : 2.4
                let rect = CGRect(x: x - w / 2, y: size.height - h, width: w, height: h)
                let colour: Color = current ? hue.strong : between ? hue.strong.opacity(0.5) : PC.ink3.opacity(major ? 0.42 : 0.22)
                ctx.fill(Path(roundedRect: rect, cornerRadius: w / 2), with: .color(colour))
            }
        }
        .mask {
            LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.18),
                                   .init(color: .black, location: 0.82), .init(color: .clear, location: 1)],
                           startPoint: .leading, endPoint: .trailing)
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .local)
            .onChanged { g in
                let start = dragStart ?? value
                if dragStart == nil { dragStart = start }
                commit(start - Double(g.translation.width / pxPerStep) * step)
            }
            .onEnded { _ in dragStart = nil }
    }

    private func commit(_ raw: Double) {
        let clean = VKScale.snap(raw, step: step, range: range)
        guard clean != value else { return }
        UISelectionFeedbackGenerator().selectionChanged()
        onChange(clean)
    }
}

// MARK: - The rest countdown

/// The rest: „Pihenő", the time big, and a bar of ticks that drains under it (a bar, never a ring). Under ten seconds the
/// numbers warm up. `VKRestBar`'s words and label.
struct PKozbenRestBar: View {
    let remaining: TimeInterval
    let total: TimeInterval
    @ScaledMetric(relativeTo: .largeTitle) private var big: CGFloat = 64
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var soon: Bool { remaining <= 10 }
    private var level: Double { total > 0 ? min(1, max(0, remaining / total)) : 0 }
    private var clock: String {
        let s = Int(max(0, remaining.rounded()))
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    var body: some View {
        VStack(spacing: 8) {
            Text("Pihenő").font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
            Text(clock)
                .font(PCFont.number(big, .semibold, relativeTo: .largeTitle))
                .foregroundStyle(soon ? PKozben.hue.strong : PC.ink)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .contentTransition(.numericText(countsDown: true))
            PKozbenTicks(fraction: level, colour: PKozben.hue.strong).frame(height: 30)
                .animation(reduceMotion ? nil : .linear(duration: 1), value: level)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Pihenő, \(Int(max(0, remaining))) másodperc van hátra")
    }
}

/// The step counter's equalizer in Porcelán: ticks in a pressed-in groove, the lit ones in the rose.
struct PKozbenTicks: View {
    let fraction: Double
    let colour: Color
    var count = 44

    var body: some View {
        let on = vkTicksOn(count: count, fraction: fraction)
        HStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { i in
                Capsule().fill(i < on ? colour : PC.ink3.opacity(0.18))
                    .frame(width: 2.6)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background { PCPressed(radius: 14) }
        .accessibilityHidden(true)
    }
}

// MARK: - The set table

/// The player's set table on one tray: a head line and one row per set. A done set is raised (it opens the correction),
/// the one he is on is pressed in with the rose rim, the waiting ones are flat and quiet.
struct PKozbenSetTable<Rows: View>: View {
    let rows: Rows
    init(@ViewBuilder rows: () -> Rows) { self.rows = rows() }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                head("#", width: PKozbenSetRow.indexWidth, align: .center)
                head("Kg", align: .center)
                head("Ism.", width: PKozbenSetRow.repsWidth, align: .center)
                head("Tart.", width: PKozbenSetRow.reserveWidth, align: .center)
                head("", width: PKozbenSetRow.verdictWidth, align: .trailing)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 7)
            VStack(spacing: 6) { rows }
        }
        // The columns are fixed widths: past xxxLarge the headers break letter by letter. VoiceOver reads each row whole.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func head(_ text: String, width: CGFloat? = nil, align: Alignment = .leading) -> some View {
        Text(text).font(PCFont.label).foregroundStyle(PC.ink3)
            .frame(width: width, alignment: align)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: align)
            .accessibilityHidden(true)
    }
}

struct PKozbenSetRow: View {
    static let indexWidth: CGFloat = 28
    static let repsWidth: CGFloat = 46
    static let reserveWidth: CGFloat = 50
    static let verdictWidth: CGFloat = 100

    let index: Int
    let kg: String
    let reps: String
    let reserve: String
    let mark: VKSetMark
    var special = false
    var onTap: (@MainActor @Sendable () -> Void)? = nil

    private var waiting: Bool { mark == .planned }
    private var live: Bool { mark == .now }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let row = HStack(spacing: 0) {
            Text("\(index)")
                .font(PCFont.number(14, .semibold, relativeTo: .footnote))
                .foregroundStyle(live ? PC.onAction : waiting ? PC.ink3 : PC.ink2)
                .frame(width: Self.indexWidth - 6, height: 24)
                .background(Capsule().fill(live ? AnyShapeStyle(PKozben.hue.strong) : AnyShapeStyle(PC.ink3.opacity(0.12))))
                .frame(width: Self.indexWidth)
            cell(kg, size: 19).frame(maxWidth: .infinity, alignment: .center)
            cell(reps, size: 17).frame(width: Self.repsWidth, alignment: .center)
            cell(reserve, size: 15, dim: true).frame(width: Self.reserveWidth, alignment: .center)
            verdict.frame(width: Self.verdictWidth, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 48)
        .frame(maxWidth: .infinity)
        .background {
            if live {
                PCPressed(radius: 16, tint: PKozben.hue).overlay(shape.strokeBorder(PKozben.hue.strong.opacity(0.7), lineWidth: 1.2))
            } else if waiting {
                shape.strokeBorder(special ? PKozben.special.opacity(0.55) : PC.hairline,
                                   style: StrokeStyle(lineWidth: 1, dash: special ? [4, 3] : []))
            } else {
                PCRaised(radius: 16)
            }
        }
        .contentShape(shape)

        Group {
            if let onTap { Button(action: onTap) { row }.buttonStyle(PCPress()) } else { row }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(index). szett, \(kg) kiló, \(reps) ismétlés, \(reserve) tartalék, \(mark.spoken)")
        .accessibilityAddTraits(onTap == nil ? [] : .isButton)
        .accessibilityHint(onTap == nil ? "" : "Javítom")
    }

    private func cell(_ text: String, size: CGFloat, dim: Bool = false) -> some View {
        Text(text).font(PCFont.number(size, .semibold, relativeTo: .body))
            .foregroundStyle(waiting ? PC.ink3 : dim ? PC.ink2 : PC.ink)
            .lineLimit(1).minimumScaleFactor(0.7)
    }

    private var tint: Color {
        switch mark {
        case .record: PKozben.goldText
        case .above, .onTarget: PC.better
        case .below: PC.worse
        case .now: PKozben.hue.text
        case .planned: PC.ink3
        }
    }

    @ViewBuilder private var verdict: some View {
        HStack(spacing: 5) {
            if mark == .record {
                PCSymbol("medal.fill", size: 18)
            } else if special && (mark == .now || mark == .planned) {
                PCSymbol("sparkles", size: 16)
            } else if mark == .above || mark == .onTarget {
                PCSymbol("checkmark").font(.caption.weight(.bold)).foregroundStyle(PC.better)
            } else if let arrow = mark.arrow {
                PCSymbol(arrow).font(.subheadline.weight(.bold)).foregroundStyle(tint)
            }
            Text(mark.word).font(.caption2.weight(.semibold)).foregroundStyle(tint)
                .lineLimit(1).minimumScaleFactor(0.8)
        }
    }
}

// MARK: - The technique and the challenge

/// Under the exercise's name: today's challenge and special last set in a sentence. The challenge wears the clay flag, a
/// technique alone its builder mark in the rose (`TechniqueHeadlineRow`'s words and label).
struct PKozbenHeadline: View {
    let text: String
    let challenge: Bool
    let technique: SetTechnique?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            if challenge {
                PCSymbol("flag.fill", size: 18).alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
            } else {
                PlanMark(techniqueMark(technique ?? .none), color: PKozben.hue.text, size: 13)
            }
            Text(text).font(PCFont.bodyStrong).foregroundStyle(challenge ? PC.ink : PKozben.hue.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Ma: \(text)")
    }
}

/// The dim line on a day that leaves the plan out (`TechniqueSkippedRow`).
struct PKozbenSkippedLine: View {
    let text: String
    let challenge: Bool
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            PlanMark(challenge ? .flag : .keep, color: PC.ink3, size: 12)
            Text(text).font(PCFont.footnote).foregroundStyle(PC.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}

/// The step card of a technique set: one line per step, the current one lit, the short rest counting down in it
/// (`TechniqueStepCard`). It is the screen's lead card, so it wears the rose.
struct PKozbenStepCard: View {
    let technique: SetTechnique
    let lines: [String]
    let current: Int
    let remaining: TimeInterval?
    let total: TimeInterval?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                PlanMark(techniqueMark(technique), color: PKozben.hue.text, size: 17)
                Text("\(technique.name) · ez az utolsó sorozat")
                    .font(.caption.weight(.semibold)).foregroundStyle(PKozben.hue.text)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            ForEach(Array(lines.enumerated()), id: \.offset) { i, text in
                HStack(spacing: 12) {
                    ZStack {
                        if i < current {
                            Circle().fill(PC.better).frame(width: 26, height: 26)
                            PlanMark(.check, color: PC.onAction, size: 13)
                        } else if i == current {
                            Circle().fill(PKozben.hue.strong).frame(width: 26, height: 26)
                            Text("\(i + 1)").font(.footnote.weight(.bold)).foregroundStyle(PC.onAction)
                        } else {
                            PCPressed(radius: 13).frame(width: 26, height: 26)
                            Text("\(i + 1)").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3)
                        }
                    }
                    Text(text).font(.subheadline.weight(i == current ? .semibold : .regular))
                        .foregroundStyle(i == current ? PC.ink : PC.ink2)
                        .opacity(i < current ? 0.7 : 1)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    if i == current, let remaining {
                        Text(clock(remaining)).font(PCFont.number(22, .semibold, relativeTo: .title3))
                            .foregroundStyle(PKozben.hue.text)
                            .contentTransition(.numericText(countsDown: true))
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityValue(i < current ? "kész" : (i == current ? "most" : "hátra"))
            }
            if let remaining, let total, total > 0 {
                PKozbenTicks(fraction: min(1, remaining / total), colour: PKozben.hue.strong, count: 40).frame(height: 26)
            }
        }
        .pkCard(lead: true)
    }

    private func clock(_ t: TimeInterval) -> String {
        let s = Int(max(0, t.rounded()))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

/// The half reps: a wheel he drags up for every rep, the number to beat under it (`PartialsCounter`'s words).
struct PKozbenPartials: View {
    @Binding var count: Int
    let best: Int?
    let challenge: Bool

    private var beaten: Bool { best.map { count > $0 } ?? false }

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                if challenge { PCSymbol("flag.fill", size: 20) } else { PlanMark(.partials, color: PKozben.hue.text, size: 18) }
                Text(challenge ? "Kihívás · azonnal, pihenő nélkül" : "Félismétlések · azonnal")
                    .font(.caption.weight(.semibold)).foregroundStyle(PKozben.hue.text)
            }
            Text("Félismétlések, amennyi megy").font(PCFont.display(26, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                .multilineTextAlignment(.center)
            Text("Csak az alsó, nyújtott fele a mozgásnak. Számold, és állj meg, amikor már nem megy tisztán.")
                .font(PCFont.body).foregroundStyle(PC.ink2).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            PKozbenWheel(count: $count, accent: beaten ? PKozben.goldText : PC.ink)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Félismétlések: \(count). \(caption)")
                .accessibilityAdjustableAction { dir in
                    switch dir {
                    case .increment: count += 1
                    case .decrement: count = max(0, count - 1)
                    @unknown default: break
                    }
                }
            HStack(spacing: 6) {
                if beaten { PCSymbol("medal.fill", size: 18) }
                Text(caption).font(.footnote.weight(.semibold)).foregroundStyle(beaten ? PKozben.goldText : PC.ink2)
            }
            Text("görgesd felfelé minden ismétlésnél").font(.caption).foregroundStyle(PC.ink3)
        }
        .padding(.top, 4)
        .sensoryFeedback(.selection, trigger: count)
    }

    private var caption: String {
        if beaten { return "új csúcs" }
        if let best { return "a csúcsod \(best)" }
        return "még nincs csúcsod"
    }
}

/// `PartialsWheel` on porcelain: the count big in a pressed-in band, two faint steps above and below.
struct PKozbenWheel: View {
    @Binding var count: Int
    let accent: Color
    @State private var dragStart: Int?
    private let rowHeight: CGFloat = 46

    var body: some View {
        VStack(spacing: 0) {
            faint(count - 2, far: true)
            faint(count - 1, far: false)
            Text("\(count)").font(PCFont.number(72, .semibold, relativeTo: .largeTitle))
                .foregroundStyle(accent).contentTransition(.numericText()).frame(height: 88)
                .frame(maxWidth: .infinity)
                .background { PCPressed(radius: 22).padding(.horizontal, 40) }
                .contentShape(Rectangle())
                .highPriorityGesture(DragGesture(minimumDistance: 3).onChanged { g in
                    let start = dragStart ?? count
                    if dragStart == nil { dragStart = start }
                    count = PartialsWheel.count(start: start, dragHeight: g.translation.height, rowHeight: rowHeight)
                }.onEnded { _ in dragStart = nil })
            faint(count + 1, far: false)
            faint(count + 2, far: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background { PCRaised(radius: 28) }
    }

    @ViewBuilder private func faint(_ v: Int, far: Bool) -> some View {
        Button { if v >= 0 { count = v } } label: {
            Text(v >= 0 ? "\(v)" : " ").font(PCFont.number(far ? 22 : 30, .semibold, relativeTo: .title2))
                .foregroundStyle(PC.ink3.opacity(far ? 0.35 : 0.7))
                .frame(maxWidth: .infinity).frame(height: rowHeight).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(v < 0)
    }
}

/// The small play mark on the exercise's photo when it opens the technique video.
struct PKozbenPlayBadge: View {
    var body: some View {
        PCSymbol("play.fill").font(.system(size: 9, weight: .bold)).foregroundStyle(PC.onAction)
            .padding(.leading, 1.5)
            .frame(width: 24, height: 24)
            .background(Circle().fill(LinearGradient(colors: [PC.actionGlow, PC.action], startPoint: .top, endPoint: .bottom)))
            .accessibilityHidden(true)
    }
}


extension PKozben {
    /// The one sentence under the arrow after a set (owner, 2026-12-21: „elég annyi, hogy felfelé mutató nyíl és egy
    /// mondat"). The verdict alone decides it, so weight and reps can never tell two different stories.
    static func verdictSentence(_ verdict: SetVerdict, record title: String?) -> String {
        switch verdict {
        case .record: "\(title ?? "Új rekord")!"
        case .above: "A tervezettnél jobban sikerült!"
        case .onTarget: "Pont a terv szerint sikerült."
        case .below: "Ez most a tervezettnél kevesebb lett."
        }
    }
}


/// A small door under the exercise's name: a clay icon in a raised capsule, with a short value beside it when it has one
/// (the medal with his best). The hit area is 44 pt tall whatever the drawn size.
struct PKozbenQuickButton: View {
    let symbol: String
    var text: String? = nil
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                PCSymbol(symbol, size: 20)
                if let text {
                    Text(text).font(PCFont.number(14, .semibold, relativeTo: .subheadline)).foregroundStyle(PKozben.goldText)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, text == nil ? 7 : 10).frame(minWidth: 36, minHeight: 34)
            .background { PCRaised(radius: 17) }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(PCPress())
        .accessibilityLabel(label)
    }
}

/// „Lecserélem" as one row (owner, 2026-12-21): it asks how long the swap lasts — today only, or in the mesocycle
/// too — and opens the same swap sheet as the two old rows did.
struct PKozbenSwapRow: View {
    let today: () -> Void
    let forGood: () -> Void
    @State private var asking = false

    var body: some View {
        Button { asking = true } label: {
            PCShelfRow(symbol: "arrow.triangle.2.circlepath", hue: PKozben.hue, title: "Lecserélem másra", opens: true)
        }
        .buttonStyle(PCPress())
        .frameProbe("menu.swap")
        .confirmationDialog("Meddig cseréljük?", isPresented: $asking, titleVisibility: .visible) {
            Button("Csak ma") { today() }
            Button("A mezociklusban is") { forGood() }
            Button("Mégse", role: .cancel) {}
        }
    }
}
