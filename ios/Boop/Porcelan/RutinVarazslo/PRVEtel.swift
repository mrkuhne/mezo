import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Étel: how his day is split, how the week follows his training, the meals of a day

/// The energy split of a day drawn as one bar: carbohydrate, protein, fat.
struct PRVSplitBar: View {
    let p: Double
    let c: Double
    let f: Double
    var height: CGFloat = 8
    var body: some View {
        let s = PRVLines.split(p: p, c: c, f: f)
        GeometryReader { g in
            let w = max(0, g.size.width - 4)
            HStack(spacing: 2) {
                Capsule().fill(PCHue.carbs.strong).frame(width: w * s.c)
                Capsule().fill(PCHue.protein.strong).frame(width: w * s.p)
                Capsule().fill(PCHue.fat.strong)
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// A few choices as low raised keys in a row; the chosen one pressed in. A key may carry a word under it („ajánlott").
struct PRVKeys<Option: Hashable>: View {
    let options: [Option]
    let selected: Option
    let name: (Option) -> String
    var under: (Option) -> String? = { _ in nil }
    var spoken: (Option) -> String
    let onPick: (Option) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let words = options.contains { name($0).count > 3 }
        let layout = typeSize.isAccessibilitySize && words ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        layout {
            ForEach(options, id: \.self) { o in
                let on = o == selected
                Button { onPick(o) } label: {
                    VStack(spacing: 1) {
                        Text(name(o)).font(words ? PCFont.bodyStrong : PCFont.number(22, .semibold, relativeTo: .title3))
                            .foregroundStyle(on ? PC.ink : PC.ink2).lineLimit(1).minimumScaleFactor(0.7)
                        if let u = under(o), !typeSize.isAccessibilitySize {
                            Text(u).font(.system(.caption2, design: .rounded).weight(.semibold)).foregroundStyle(PC.actionText)
                                .lineLimit(1).minimumScaleFactor(0.7)
                        }
                    }
                    .padding(.horizontal, 6).padding(.bottom, under(o) == nil ? 0 : 6)
                    .frame(maxWidth: .infinity, minHeight: 60)
                    .background { if on { PCPressed(radius: 18) } else { PCRaised(radius: 18) } }
                    .overlay(alignment: .bottom) { if on { Capsule().fill(PC.action).frame(width: 22, height: 3).padding(.bottom, 4) } }
                    .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(PCPress(tick: false))
                .accessibilityLabel(spoken(o))
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
        .sensoryFeedback(.selection, trigger: selected)
    }
}

/// The day he is choosing, always in sight over „Tovább": a ring cut by energy with the kcal in it, and the three macros
/// beside it. It moves with every pick while the styles scroll behind it (owner, 2026-12-23).
struct PRVMacroRing: View {
    let kcal: Double
    let p: Double
    let c: Double
    let f: Double
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let s = PRVLines.split(p: p, c: c, f: f)
        HStack(spacing: 14) {
            // at the accessibility sizes the words need the ring's room
            if !typeSize.isAccessibilitySize { ring(s) }
            VStack(alignment: .leading, spacing: 5) {
                if typeSize.isAccessibilitySize {
                    Text("\(rtNum(kcal)) kcal").font(PCFont.number(17, .semibold, relativeTo: .body)).foregroundStyle(PC.ink)
                }
                row(.carbs, "Szénhidrát", c, s.c, .carbs)
                row(.protein, "Fehérje", p, s.p, .protein)
                row(.fat, "Zsír", f, s.f, .fat)
            }
            .frame(maxWidth: .infinity)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background { PCRaised(radius: 24) }
        .animation(reduceMotion ? nil : .snappy(duration: 0.4), value: [kcal, p, c, f])
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Egy átlagos napod: \(rtNum(kcal)) kilokalória, szénhidrát \(rtNum(c)) gramm, fehérje \(rtNum(p)) gramm, zsír \(rtNum(f)) gramm")
    }

    private func ring(_ s: (c: Double, p: Double, f: Double)) -> some View {
        ZStack {
            arc(0, s.c, .carbs); arc(s.c, s.c + s.p, .protein); arc(s.c + s.p, 1, .fat)
            VStack(spacing: -1) {
                Text(rtNum(kcal)).font(PCFont.number(20, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                    .contentTransition(.numericText(value: kcal))
                Text("kcal").font(.system(.caption2, design: .rounded).weight(.semibold)).foregroundStyle(PC.ink2)
            }
            .dynamicTypeSize(...DynamicTypeSize.large)
        }
        .frame(width: 96, height: 96)
    }

    private func arc(_ a: Double, _ b: Double, _ hue: PCHue) -> some View {
        Circle().inset(by: 6).trim(from: a + 0.006, to: max(b - 0.006, a + 0.007))
            .stroke(hue.strong, style: StrokeStyle(lineWidth: 12, lineCap: .butt)).rotationEffect(.degrees(-90))
    }

    private func row(_ macro: DayMacro, _ name: String, _ grams: Double, _ share: Double, _ hue: PCHue) -> some View {
        HStack(spacing: 8) {
            PEtelMacroIcon(macro: macro, size: 24)
            Text(name).font(PCFont.footnote).foregroundStyle(PC.ink2)
            Spacer(minLength: 4)
            Text("\(rtNum(grams)) g").font(PCFont.number(17, .semibold, relativeTo: .body)).foregroundStyle(PC.ink)
                .contentTransition(.numericText(value: grams))
            Text("\(Int((share * 100).rounded()))%").font(PCFont.footnote.weight(.semibold)).foregroundStyle(hue.text)
                .frame(minWidth: 38, alignment: .trailing)
        }
        .monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
    }
}

/// 12 · „Milyen arányokat szeretnél megcélozni?" The six styles, each with its own split drawn; the day they make stays
/// over „Tovább".
struct PRVArany: View {
    @Environment(RTModel.self) private var d

    var body: some View {
        let m = d.styleGrams(d.macroStyle)
        PRVStep(step: .arany, title: "Milyen arányokat szeretnél megcélozni?", chapter: false) {
            VStack(spacing: 10) { ForEach(rtStyles, id: \.key) { row($0) } }
                .sensoryFeedback(.selection, trigger: d.macroStyle)
        } foot: {
            VStack(spacing: 12) {
                PRVMacroRing(kcal: d.avgKcal, p: m.p, c: m.c, f: m.f)
                PRVFoot(step: .arany)
            }
        }
    }

    private static let symbols = ["balanced": "scalemass.fill", "high_protein": "bolt.fill", "high_carb": "figure.run",
                                  "low_carb": "leaf.fill", "keto": "drop.fill", "custom": "target"]

    private func row(_ s: (key: String, name: String, line: String, art: String)) -> some View {
        let on = d.styleCard == s.key, rec = d.recommendedStyle == s.key
        let m = d.styleGrams(s.key)
        let warning = PRVLines.styleWarning(s.key, picked: on, tight: m.tight, intenseSport: d.intenseSport)
        return VStack(alignment: .leading, spacing: 12) {
            Button { if !on { d.macroStyle = s.key } } label: {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 14) {
                        PCGlyphSeat(Self.symbols[s.key] ?? "fork.knife", hue: on ? .action : .neutral, size: 42)
                        VStack(alignment: .leading, spacing: 2) {
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: 8) { title(s.name); if rec { PCStatusPill("ajánlott") } }
                                VStack(alignment: .leading, spacing: 4) { title(s.name); if rec { PCStatusPill("ajánlott") } }
                            }
                            Text(s.line).font(PCFont.footnote).foregroundStyle(PC.ink2).multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 4)
                        if on { PRVTick() }
                    }
                    PRVSplitBar(p: m.p, c: m.c, f: m.f)
                    if rec {
                        Text(d.whyLine).font(PCFont.footnote).foregroundStyle(PC.ink2).multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PCPress(tick: false))
            .accessibilityLabel("\(s.name)\(rec ? ", ajánlott" : ""). \(s.line) \(rec ? d.whyLine + " " : "")Szénhidrát \(rtNum(m.c)) gramm, fehérje \(rtNum(m.p)) gramm, zsír \(rtNum(m.f)) gramm.")
            .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            if let warning {
                Label(warning, systemImage: "exclamationmark.circle.fill").font(PCFont.footnote).foregroundStyle(PCHue.load.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if s.key == "custom", on { custom }
        }
        .padding(16)
        .environment(\.pcSeatLift, !on)
        .background { if on { PCPressed(radius: 24) } else { PCRaised(radius: 24) } }
        .accessibilityElement(children: .contain)
    }

    private func title(_ t: String) -> some View {
        Text(t).font(PCFont.tile).foregroundStyle(PC.ink).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
    }

    private var custom: some View {
        VStack(spacing: 14) {
            PRVStepper(label: "Fehérje", value: "\(rtDec(d.customProtein)) g/kg",
                      onDown: { d.stepProtein(-0.1) }, onUp: { d.stepProtein(0.1) })
                .lineLimit(1).minimumScaleFactor(0.7)     // the smallest iPhone: the amount stays in one line
            VStack(alignment: .leading, spacing: 10) {
                PRVGroupHead(title: "Zsír aránya")
                PCScale(label: "Zsír aránya, százalék", value: (d.customFat * 100).rounded(), step: 1,
                        range: (d.customFatFloor * 100).rounded(.up)...45, hue: .food, format: { "\(Int($0)) %" },
                        onChange: { d.customFat = $0 / 100 },
                        onSet: { d.typeFat($0) })
                Text("Ami a fehérje és a zsír mellett marad, az szénhidrát.").font(PCFont.footnote).foregroundStyle(PC.ink3)
            }
        }
        .padding(.top, 2)
    }
}

/// `PCStepper`, with its name above the amount at the accessibility sizes, where the two do not fit side by side.
struct PRVStepper: View {
    let label: String
    let value: String
    let onDown: () -> Void
    let onUp: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                Text(label).font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                HStack(spacing: 8) {
                    PCRoundButton("minus", label: "Kevesebb", size: 40, action: onDown)
                    Text(value).font(PCFont.number(22, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                        .lineLimit(1).minimumScaleFactor(0.5).frame(maxWidth: .infinity)
                    PCRoundButton("plus", label: "Több", size: 40, action: onUp)
                }
            }
            .padding(16)
            .background { PCRaised(radius: 24) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label).accessibilityValue(value)
            .accessibilityAdjustableAction { a in
                switch a { case .increment: onUp(); case .decrement: onDown(); default: break }
            }
        } else {
            PCStepper(label: label, value: value, onDown: onDown, onUp: onUp)
        }
    }
}

/// The filled tick of a chosen row.
struct PRVTick: View {
    var body: some View {
        Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(PC.onAction)
            .frame(width: 24, height: 24).background(Circle().fill(PC.action)).accessibilityHidden(true)
    }
}

/// 13 · „Mikor egyél többet?" His seven days as columns on one floor, and the three ways to share the same week.
struct PRVHatas: View {
    @Environment(RTModel.self) private var d
    private let ways: [(title: String, line: String, symbol: String)] = [
        ("Minden nap ugyanannyi", "A legegyszerűbb, főzni is könnyebb.", "scalemass.fill"),
        ("A napjaidhoz igazítva", "Edzés- és sportnapon több szénhidrát, pihenőnapon kevesebb.", "calendar"),
        ("Erős szénhidrát-ciklus", "Pihenőnapon a szénhidrát egy részét zsír váltja. Haladóknak.", "bolt.fill"),
    ]
    var body: some View {
        PRVStep(step: .hatas, title: "Mikor egyél többet?", why: "A heti összeg és a napi \(rtNum(d.protein)) g fehérje mindhárom esetben ugyanaz.") {
            PRVWeekColumns()
            VStack(spacing: 10) {
                ForEach(0..<3, id: \.self) { i in
                    PIChoiceRow(symbol: ways[i].symbol, title: ways[i].title, line: ways[i].line, picked: d.cycle == i,
                                action: { d.cycle = i }) {
                        if i == 1 { PCStatusPill("ajánlott") }
                    }
                }
            }
            .sensoryFeedback(.selection, trigger: d.cycle)
        }
    }
}

/// Seven columns, each its energy in carbohydrate, protein and fat; the number above, the day and what is on it below.
struct PRVWeekColumns: View {
    @Environment(RTModel.self) private var d
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func symbols(_ i: Int) -> [String] {
        switch d.dayKind(i) {
        case "Edzés": ["dumbbell.fill"]
        case "Dupla": ["dumbbell.fill", "figure.volleyball"]
        case "Sport": ["figure.volleyball"]
        default: ["bed.double.fill"]
        }
    }
    var body: some View {
        let kcals = (0..<7).map { d.dayKcal($0) }, top = max(kcals.max() ?? 1, 1)
        VStack(alignment: .leading, spacing: 14) {
            (Text("\(prvK(kcals.reduce(0, +))) kcal").font(PCFont.number(26, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
             + Text("  a héten").font(PCFont.bodyStrong).foregroundStyle(PCHue.food.text))
                .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(0..<7, id: \.self) { i in
                    let m = d.dayMacros(i), s = PRVLines.split(p: m.0, c: m.1, f: m.2), h = 116 * kcals[i] / top
                    VStack(spacing: 6) {
                        Text(prvK(kcals[i])).font(.system(size: 11, weight: .semibold, design: .rounded)).monospacedDigit()
                            .foregroundStyle(PC.ink2).lineLimit(1).minimumScaleFactor(0.7).contentTransition(.numericText(value: kcals[i]))
                        VStack(spacing: 2) {
                            block(.carbs, h * s.c); block(.protein, h * s.p); block(.fat, h * s.f)
                        }
                        HStack(spacing: 1) {
                            let l = symbols(i)
                            ForEach(l, id: \.self) { PCSymbol($0, size: l.count > 1 ? 13 : 15) }
                        }
                        .foregroundStyle(PC.ink3).frame(height: 18)
                        Text(rtDays[i]).font(PCFont.label).foregroundStyle(PC.ink)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 188, alignment: .bottom)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .animation(reduceMotion ? nil : PCMotion.settle, value: d.cycle)
            HStack(spacing: 14) { key(.carbs, "szénhidrát"); key(.protein, "fehérje"); key(.fat, "zsír") }
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
        .padding(16)
        .background { PCPressed(radius: PC.wellRadius) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A héten \(prvK(kcals.reduce(0, +))) kilokalória. " + (0..<7).map { "\(rtDayNames[$0]), \(d.dayKind($0).lowercased()): \(prvK(kcals[$0]))" }.joined(separator: ", "))
    }
    private func block(_ hue: PCHue, _ h: Double) -> some View {
        RoundedRectangle(cornerRadius: 5, style: .continuous).fill(hue.strong).frame(height: max(4, h))
    }
    private func key(_ hue: PCHue, _ t: String) -> some View {
        HStack(spacing: 5) { Circle().fill(hue.strong).frame(width: 8, height: 8); Text(t).font(PCFont.label).foregroundStyle(PC.ink2).lineLimit(1).minimumScaleFactor(0.7) }
    }
}

/// Between the week's energy and the meals: what the day needs, with his own numbers.
struct PRVEtelKoz: View {
    @Environment(RTModel.self) private var d
    @Environment(\.prvMove) private var move
    @Environment(RTWizardFlow.self) private var flow
    var body: some View {
        PCShowPage(picture: "pc-ind-konyha", title: "Az izom a konyhában épül",
                   text: "Az edzés adja az ingert, a fehérje és az energia az építőanyagot. Most beosztjuk a napjaidat.",
                   mark: PRVLines.mark(.etelKoz, lancaidOn: flow.lancaidOn()), onBack: move.back) {
            PRVFacts(facts: [PRVFact(symbol: "bolt.fill", value: "\(rtNum(d.protein)) g", name: "Fehérje naponta"),
                             PRVFact(symbol: "dumbbell.fill", value: "\(prvK(d.trainDay)) kcal", name: "Edzésnapon"),
                             PRVFact(symbol: "fork.knife", value: "\(d.meals)×", name: "Étkezés naponta")], hue: .food)
        } foot: {
            PCStepFoot("Tovább", action: move.next)
        }
    }
}

/// 14 · „Hányszor eszel egy nap?" How good the split is, drawn on his day; then the number, and the meals it gives.
struct PRVEtkezes: View {
    @Environment(RTModel.self) private var d
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let v = d.verdict
        PRVStep(step: .etkezes, title: "Hányszor eszel egy nap?") {
            PRVKeys(options: [3, 4, 5, 6], selected: d.meals, name: { "\($0)" }, under: { $0 == 4 ? "ajánlott" : nil },
                    spoken: { "\($0) étkezés\($0 == 4 ? ", ajánlott" : "")" }) { d.meals = $0 }
            // the keys are too narrow for the word at these sizes
            if typeSize.isAccessibilitySize {
                Text("Ajánlott: 4").font(PCFont.footnote).foregroundStyle(PC.actionText).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 14) {
                let pill = PCStatusPill(v.label, hue: v.level == .optimal ? .recovery : v.level == .acceptable ? .food : .load)
                let reason = Text(v.reason).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if typeSize.isAccessibilitySize {
                    pill
                    reason
                } else {
                    HStack(alignment: .top, spacing: 10) { reason; pill }
                }
                PRVMealRail()
            }
            .padding(16)
            .background { PCPressed(radius: PC.wellRadius) }
            .accessibilityElement(children: .combine)
            VStack(alignment: .leading, spacing: 10) {
                PRVGroupHead(title: "Egy edzésnapod, étkezésenként \(rtNum(d.protein / Double(max(d.meals, 1))))\u{00A0}g fehérjével")
                VStack(spacing: 0) {
                    ForEach(Array(d.mealPlan.enumerated()), id: \.element.id) { i, m in
                        if i > 0 { PCRule(inset: 66) }
                        meal(m)
                    }
                }
                .padding(.vertical, 4)
                .background { PCRaised(radius: PC.tileRadius) }
            }
        }
    }

    private func meal(_ m: RTMeal) -> some View {
        HStack(spacing: 12) {
            PCGlyphSeat(m.training ? "dumbbell.fill" : "fork.knife", hue: m.training ? .load : .food, size: 38)
            VStack(alignment: .leading, spacing: 1) {
                Text(PRVLines.shown(m.name)).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                if m.training, m.line != m.name.lowercased(), !m.name.hasPrefix("Edzés előtti") {
                    Text(m.line).font(PCFont.footnote).foregroundStyle(PC.ink2)
                }
            }
            Spacer(minLength: 6)
            Text(m.time).font(PCFont.number(19, .semibold, relativeTo: .body)).foregroundStyle(PC.ink).contentTransition(.numericText())
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(m.time), \(PRVLines.shown(m.name)), \(m.line)")
    }
}

/// The day from waking to bed as one groove: his meals as beads, the training as a block.
struct PRVMealRail: View {
    @Environment(RTModel.self) private var d
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        let from = 5.0 * 60, span = 19.0 * 60
        GeometryReader { g in
            let x = { (m: Int) -> CGFloat in g.size.width * min(1, max(0, (Double(m) - from) / span)) }
            ZStack(alignment: .leading) {
                Capsule().fill(PC.tileLow).frame(height: 10)
                ForEach(Array(d.session.enumerated()), id: \.offset) { _, s in
                    Capsule().fill(PCHue.load.strong.opacity(0.75)).frame(width: max(10, x(s.1) - x(s.0)), height: 10).offset(x: x(s.0))
                }
                ForEach(Array(d.mealTimes.sorted().enumerated()), id: \.offset) { _, t in
                    Circle().fill(PCHue.food.strong).overlay(Circle().strokeBorder(PC.tile, lineWidth: 2.5))
                        .frame(width: 20, height: 20).offset(x: min(g.size.width - 20, max(0, x(t) - 10)))
                }
            }
            .frame(height: 22)
        }
        .frame(height: 22)
        .animation(reduceMotion ? nil : PCMotion.settle, value: d.meals)
        .accessibilityHidden(true)
    }
}
