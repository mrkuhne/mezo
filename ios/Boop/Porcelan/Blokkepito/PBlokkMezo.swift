import SwiftUI
import BoopCore
import BoopDesign

// Mezociklus (rebuild row 21): the weeks as columns he can press (which one is light) with the length beside them, then
// the training style, how long a session may last, and the two switches. The rules are `BlockDraft`'s.

struct PBlokkMezo: View {
    let model: BlockBuilderModel
    /// The Rutin wizard: the length comes from the Cél step, so the weeks are only shown.
    let fixedWeeks: Int?
    /// The Rutin's length without the alternating weeks; nil = the block's own.
    var weeksAfterOff: Int?
    var onWeeks: ((Int) -> Void)?
    /// Leaving „Két sorozat bukásig" keeps every exercise at its two sets: he is asked before.
    @State private var leavingAllout: BlockStyle?
    /// Turning the alternating weeks off drops the B week: he is asked before.
    @State private var leavingWeeks = false
    /// An even length has no full rounds and a light week: he picks the new one.
    @State private var askingLength = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: PC.groupGap) {
            PBlokkWeeks(model: model, fixedWeeks: fixedWeeks)
            // Only before the start: a running block keeps the weeks it began with. The Rutin wizard is where a new block
            // is made and it starts it at the end, so the switch has to stand there as well.
            // A closing block of one to three weeks has no round to alternate in.
            if !model.started, (model.draft?.weeks ?? 0) >= 4 { alternating }
            style
            if fixedWeeks == nil { minutes }
            switches
        }
        .confirmationDialog("A sorozatok kettőn maradnak", isPresented: Binding(get: { leavingAllout != nil }, set: { if !$0 { leavingAllout = nil } }),
                            titleVisibility: .visible) {
            PCSystemButton("Váltok") { if let s = leavingAllout { withAnimation(reduceMotion ? nil : .snappy) { model.draft?.style = s } }; leavingAllout = nil }
            PCSystemButton("Mégsem", role: .cancel) { leavingAllout = nil }
        } message: {
            Text("A „Két sorozat bukásig” módban minden gyakorlat két sorozatos. Váltás után is kettőn maradnak; a Napok résznél vagy az „Igazítsd a sávba” gombbal emelheted vissza őket.")
        }
    }

    private var alternating: some View {
        PCTray {
            PCSwitchRow("Váltott hetek", line: alternatingLine, symbol: "calendar",
                        isOn: Binding(get: { model.draft?.alternates ?? false }, set: { on in
                            if on, model.draft?.roundLengths == [model.draft?.weeks ?? 0] { turn { $0.turnOnWeeks() } }
                            else if on { askingLength = true }
                            else if model.draft?.sameWeeks == true { turn { $0.turnOffWeeks(to: weeksAfterOff) } }
                            else { leavingWeeks = true }
                        }))
        }
        .confirmationDialog(lengthTitle, isPresented: $askingLength, titleVisibility: .visible) {
            ForEach(model.draft?.roundLengths ?? [], id: \.self) { n in
                PCSystemButton("\(n) hét: \(n / 2) A, \(n / 2) B, 1 könnyű") { turn { $0.turnOnWeeks(length: n) } }
            }
            PCSystemButton("Mégsem", role: .cancel) {}
        } message: { Text(lengthText) }
        .confirmationDialog("Kikapcsolod a váltott heteket?", isPresented: $leavingWeeks, titleVisibility: .visible) {
            PCSystemButton("Kikapcsolom", role: .destructive) { turn { $0.turnOffWeeks(to: weeksAfterOff) } }
            PCSystemButton("Mégsem", role: .cancel) {}
        } message: { Text(leavingText) }
    }

    private var alternatingLine: String { [weeksLine, model.movedStart.map(PBlokkText.movesTo)].compactMap { $0 }.joined(separator: " ") }

    private var weeksLine: String {
        guard let d = model.draft, d.alternates else { return "Két külön heted lesz, és hétről hétre váltják egymást." }
        guard d.sameWeeks else { return "Az A és a B hét felváltva jön, mindkettő ugyanannyiszor." }
        return fixedWeeks == nil ? "Most mindkét hét egyforma. A Napok résznél írhatod át a B\u{00A0}hetet."
            : "Most mindkét hét egyforma. A következő lépésben írhatod át a B\u{00A0}hetet."
    }

    /// 8 weeks → „7 vagy 9 hét legyen?": A and B come equally often only in full rounds.
    private var lengthTitle: String {
        let all = (model.draft?.roundLengths ?? []).map(String.init)
        return "\(all.joined(separator: " vagy "))\u{00A0}hét legyen?"
    }

    private var lengthText: String {
        guard let d = model.draft else { return "" }
        return "\(d.weeks)\u{00A0}hétből \(d.weeks - 1) a kemény, így az A hét eggyel többször jönne, mint a B."
            + (fixedWeeks == nil ? "" : " A Rutinod hossza is ehhez igazodik.")
    }

    private var leavingText: String {
        let gone = model.draft?.onlyInB ?? []
        let back = model.draft.map { d in
            let n = weeksAfterOff ?? d.weeksAfterOff
            return n == d.weeks ? "" : " A blokk újra \(n) hetes lesz."
        } ?? ""
        return (gone.isEmpty ? "Minden hét az A hét szerint megy tovább. Egyik edzésed sem tűnik el, csak a B hét beosztása."
            : "Minden hét az A hét szerint megy tovább. Ami csak a B héten szerepelt, eltűnik: \(gone.joined(separator: ", ")).") + back
    }

    private func turn(_ change: (inout BlockDraft) -> Void) {
        guard var d = model.draft else { return }
        change(&d)
        withAnimation(reduceMotion ? nil : .snappy) { model.draft = d; if fixedWeeks != nil { onWeeks?(d.weeks) } }
    }

    private var style: some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead("Edzésmód", line: model.draft?.style == nil ? "Most nincs: a gyakorlatok a saját beállításukkal mennek." : "Amit egy gyakorlatnál te állítottál be, az megmarad.")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: PC.gap), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: PC.gap) {
                ForEach(BlockStyle.allCases, id: \.self) { item in
                    let on = model.draft?.style == item
                    Button {
                        if model.draft?.style == .allout, item != .allout { leavingAllout = item }
                        else { withAnimation(reduceMotion ? nil : .snappy) { model.draft?.style = item } }
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack { PCGlyphSeat(PBlokkText.symbol(item), hue: PBlokk.hue, size: 40); Spacer(); PAloldalRadio(on: on) }
                            Text(item.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                            Text(item.line).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                        .multilineTextAlignment(.leading)
                        .padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .background { PCRaised(radius: PC.tileRadius, tint: on ? PBlokk.hue : nil) }
                        .contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
                    }
                    .buttonStyle(PCPress())
                    .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                }
            }
        }
    }

    /// Not saved with the block; „Nincs" hides the heti keret.
    private var minutes: some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead("Meddig tarthat egy edzés")
            NKFlowRow(spacing: 8, rowSpacing: 8) {
                // A target outside the choices shows as its own, selected chip.
                ForEach(Array(Set(NewBlockModel.minuteChoices + [model.minutesTarget].compactMap { $0 })).sorted(), id: \.self) { m in
                    PCChip("\(m) perc", selected: model.minutesTarget == m) { model.minutesTarget = m }
                }
                PCChip("Nincs", selected: model.minutesTarget == nil) { model.minutesTarget = nil }
            }
        }
    }

    private var switches: some View {
        PCTray {
            VStack(spacing: 0) {
                PCSwitchRow("Technikák", line: "Pihenős drop, drop set, myo set és félismétlés a stabil gyakorlatok utolsó sorozatán. A könnyű héten nincs.",
                            symbol: "bolt.fill",
                            isOn: Binding(get: { model.draft?.techniquesEnabled ?? false }, set: { model.draft?.techniquesEnabled = $0 }))
                // The weekly review belongs to a running mezociklus; a template does not carry it.
                if !model.isTemplate {
                    PCRule()
                    PCSwitchRow("A heti javaslatot én hagyom jóvá", line: "Hétfőn átnézed, mi változna. Kikapcsolva magától életbe lép.",
                                symbol: "checklist",
                                isOn: Binding(get: { model.draft?.reviewMode == .manual }, set: { model.draft?.reviewMode = $0 ? .manual : .auto }))
                }
            }
        }
    }
}

/// The whole block week by week: the sets of each week as a column, the light one lower and pale. A press asks whether
/// that week should be the light one; the length is changed with minus and plus in the corner.
struct PBlokkWeeks: View {
    let model: BlockBuilderModel
    let fixedWeeks: Int?
    @State private var note: String?
    @State private var lightAsk: Int?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The weeks already started: they keep their phase and are never cut. 0 for a template and a planned run.
    private var started: Int { model.isTemplate ? 0 : (model.draft?.startedWeek ?? 0) }
    /// An A–B block grows by a round.
    private var step: Int { model.draft?.alternates == true ? 2 : 1 }
    /// A started week already holds the light week: no second one.
    private var lightSpent: Bool { model.draft.map { $0.phaseCurve.prefix(started).contains("Deload") } ?? false }

    var body: some View {
        if let draft = model.draft {
            let range = draft.weekRange(started: started)
            PCSceneCard(hue: PBlokk.hue, scene: "naptar", object: "pc-obj-naptar", fallback: "calendar", height: fixedWeeks == nil ? 132 : 0, share: 0.36, figureShown: fixedWeeks == nil) {
                VStack(alignment: .leading, spacing: 10) {
                    (Text("\(fixedWeeks ?? draft.weeks)").font(PCFont.number(44, .semibold, relativeTo: .largeTitle)) + Text(" hét").font(PCFont.tile))
                        .foregroundStyle(PC.ink).contentTransition(.numericText())
                    if fixedWeeks == nil {
                        HStack(spacing: 10) {
                            PCRoundButton("minus", label: step == 2 ? "Két héttel kevesebb" : "Egy héttel kevesebb") { change(to: draft.weeks - step, from: draft, range: range) }
                                .opacity(draft.weeks > range.lowerBound ? 1 : 0.45)
                            PCRoundButton("plus", label: step == 2 ? "Két héttel több" : "Egy héttel több") { change(to: draft.weeks + step, from: draft, range: range) }
                                .opacity(draft.weeks < range.upperBound ? 1 : 0.45)
                        }
                    }
                }
            } foot: {
                VStack(alignment: .leading, spacing: 12) {
                    columns(draft)
                    Text(note ?? hint(draft, range: range)).font(PCFont.footnote).foregroundStyle(note == nil ? PC.ink2 : PBlokk.hue.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .confirmationDialog("Ez legyen a könnyítő hét?", isPresented: Binding(get: { lightAsk != nil }, set: { if !$0 { lightAsk = nil } }),
                                titleVisibility: .visible, presenting: lightAsk) { w in
                PCSystemButton("A \(w). hét legyen könnyítő") { setLight(w, draft: draft) }
                if draft.lightWeek != nil { PCSystemButton("Ne legyen könnyítő hét") { setLight(nil, draft: draft) } }
                PCSystemButton("Mégsem", role: .cancel) {}
            } message: { _ in Text("A hátralévő hetek terhelése ehhez igazodik.") }
        }
    }

    private func columns(_ draft: BlockDraft) -> some View {
        let path = model.evaluation?.path ?? []
        let peak = CGFloat(max(1, path.map(\.total).max() ?? 1))
        let n = max(1, draft.weeks)
        return PBlokkColumns(count: n, spacing: n > 8 ? 3 : 6, rowSpacing: 5) {
            ForEach(1...n, id: \.self) { w in
                let p = path.first { $0.week == w }
                let light = w == draft.lightWeek
                let locked = w <= started
                Button {
                    if locked { note = "A már elkezdett hetek nem változnak." }
                    else if lightSpent { note = "A könnyítő hét már megvolt vagy most tart, ebben a mezociklusban nem lehet másik." }
                    else if draft.alternates { note = "Váltott heteknél a könnyű hét mindig a legvégén jön, az utolsó A és B hét után." }
                    else { lightAsk = w }
                } label: {
                    VStack(spacing: 5) {
                        Text(p.map { "\($0.total)" } ?? " ").font(PCFont.number(15, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink)
                            .lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText())
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(light ? AnyShapeStyle(PCHue.recovery.strong.opacity(0.55)) : AnyShapeStyle(PBlokk.hue.strong.opacity(locked ? 0.45 : 0.9)))
                            .overlay(alignment: .bottom) {
                                if locked { Image(systemName: "lock.fill").font(.system(size: 9, weight: .bold)).foregroundStyle(PC.tile).padding(.bottom, 6) }
                            }
                            .frame(height: max(22, 78 * CGFloat(p?.total ?? 0) / peak))
                        word(draft.alternates && !light ? "\(w). \(BlockWeek.of(w).rawValue)" : "\(w).", font: .system(.footnote, design: .rounded).weight(.semibold),
                             color: w == started ? PBlokk.hue.text : PC.ink2)
                        if !draft.alternates { word(light ? "Könnyű" : PBlokkText.phase(p?.phase ?? ""), font: .system(.caption2, design: .rounded), color: PC.ink3) }
                    }
                    // Its own height, or the taller columns would shrink their words.
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity).contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .disabled(fixedWeeks != nil)
                .accessibilityLabel(label(w, p, light: light, locked: locked, techniques: draft.techniquesEnabled))
                .accessibilityHint(locked || fixedWeeks != nil || draft.alternates ? "" : "Koppints, hogy könnyítő hét legyen")
            }
            // One word for a round: its A and B week are at the same step.
            if draft.alternates {
                ForEach(0..<(n + 1) / 2, id: \.self) { r in
                    // One column is too narrow for the light week's word in large type; the line under the chart says it.
                    Text(r < n / 2 ? PBlokkText.phase(draft.phaseCurve[safe: 2 * r] ?? "") : typeSize.isAccessibilitySize ? " " : "Könnyű")
                        .font(.system(.caption2, design: .rounded)).foregroundStyle(PC.ink3)
                        .lineLimit(1).minimumScaleFactor(0.55)
                        .padding(.top, 5).frame(maxWidth: .infinity)
                        .overlay(alignment: .top) { Capsule().fill(PC.ink3.opacity(0.35)).frame(height: 1.5).padding(.horizontal, 5) }
                        .accessibilityHidden(true)
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    /// A word under a column in one line's height whatever it shrinks to, so every column stands on the same line.
    private func word(_ text: String, font: Font, color: Color) -> some View {
        Text(" ").font(font).frame(maxWidth: .infinity)
            .overlay { Text(text).font(font).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.55) }
    }

    private func label(_ w: Int, _ p: WirePathWeek?, light: Bool, locked: Bool, techniques: Bool) -> String {
        var parts = ["\(w). hét"]
        if model.draft?.alternates == true, !light { parts.append(BlockWeek.of(w).title) }
        if let p {
            parts += [light ? "könnyítő" : PBlokkText.phase(p.phase), "\(p.total) sorozat"]
            if PBlokkText.techniqueWeek(p, enabled: techniques) { parts.append("technikákkal") }
        }
        if locked { parts.append("elkezdett, zárt") }
        return parts.joined(separator: ", ")
    }

    private func hint(_ draft: BlockDraft, range: ClosedRange<Int>) -> String {
        if draft.alternates {
            let light = "A könnyű héten az A hét napjai jönnek, feleannyi sorozattal."
            return fixedWeeks != nil ? "Pontosan addig tart, ameddig a Rutinod. \(light)" : light
        }
        if fixedWeeks != nil { return "Pontosan addig tart, ameddig a Rutinod. A hosszát a Cél lépésnél állítod." }
        var lines = [started > 0 ? "Az elkezdett hetek zárva vannak. Koppints egy későbbire, ha az legyen a könnyű hét."
                                 : "Koppints arra a hétre, amelyik könnyű legyen. A\u{00A0}Hangsúly izmok addig hétről hétre nőnek."]
        // Said before he saves: a longer block can run into the next planned one; the server decides.
        if !model.isTemplate, let original = model.original, draft.weeks > original.weeks {
            lines.append("Ha az új vég belecsúszik a következő tervezett mezociklusodba, a mentés nem engedi; akkor rövidíts, vagy told el azt.")
        }
        return lines.joined(separator: " ")
    }

    private func change(to weeks: Int, from draft: BlockDraft, range: ClosedRange<Int>) {
        guard range.contains(weeks) else {
            note = draft.alternates && lightSpent ? "A könnyű hét már tart, ez a mezociklus vége."
                : weeks < range.lowerBound
                ? (started > 0 ? "Az elkezdett heteket nem lehet levágni: legalább \(range.lowerBound) hét marad."
                               : "Ennél rövidebb mezociklus nem lehet: legalább \(range.lowerBound) hét kell.")
                : "Legfeljebb \(range.upperBound) hét lehet."
            return
        }
        // Only a light week still ahead moves; one that sat on the last week stays the last when the block grows.
        let ahead = draft.lightWeek(after: started)
        let light = ahead.map { $0 == draft.weeks && weeks > draft.weeks ? weeks : $0 }
        var moved = false
        apply { moved = $0.setWeeks(weeks, lightWeek: light, started: started) }
        if moved { note = "A könnyítő hét átkerült az utolsó, \(weeks). hétre." }
        else if light != nil, light != ahead { note = "A könnyítő hét a végére, a \(weeks). hétre került." }
        else { note = nil }
    }

    private func setLight(_ week: Int?, draft: BlockDraft) {
        apply { _ = $0.setWeeks(draft.weeks, lightWeek: week, started: started) }
        note = week.map { "A könnyítő hét a \($0). hét. A heti emelés újraszámolódik." } ?? "Nincs könnyítő hét."
    }

    private func apply(_ change: (inout BlockDraft) -> Void) {
        guard var d = model.draft else { return }
        change(&d)
        withAnimation(reduceMotion ? nil : .snappy) { model.draft = d }
    }
}

/// Equal columns across the whole width, standing on one line; what comes after the first `count` views is a second row
/// where each spans two columns, the last one what is left. (A `Grid` with spanning cells grew wider than its card.)
struct PBlokkColumns: Layout {
    let count: Int
    let spacing: CGFloat
    let rowSpacing: CGFloat

    static func column(_ width: CGFloat, count: Int, spacing: CGFloat) -> CGFloat {
        max(0, (width - spacing * CGFloat(count - 1)) / CGFloat(max(1, count)))
    }

    /// The first column and how many columns the second row's `i`th view takes.
    static func span(_ i: Int, count: Int) -> (from: Int, columns: Int) { (2 * i, min(2, count - 2 * i)) }

    private func rows(_ subviews: Subviews, _ column: CGFloat) -> (first: CGFloat, second: CGFloat) {
        func height(_ v: LayoutSubview, _ columns: Int) -> CGFloat {
            v.sizeThatFits(.init(width: column * CGFloat(columns) + spacing * CGFloat(columns - 1), height: nil)).height
        }
        return (subviews.prefix(count).map { height($0, 1) }.max() ?? 0,
                subviews.dropFirst(count).enumerated().map { height($1, Self.span($0, count: count).columns) }.max() ?? 0)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 320, height: 0)).width
        let r = rows(subviews, Self.column(width, count: count, spacing: spacing))
        return CGSize(width: width, height: r.first + (r.second > 0 ? rowSpacing + r.second : 0))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let column = Self.column(bounds.width, count: count, spacing: spacing), r = rows(subviews, column)
        for (i, v) in subviews.enumerated() {
            let (from, columns) = i < count ? (i, 1) : Self.span(i - count, count: count)
            let width = column * CGFloat(columns) + spacing * CGFloat(columns - 1)
            v.place(at: CGPoint(x: bounds.minX + CGFloat(from) * (column + spacing), y: bounds.minY + r.first + (i < count ? 0 : rowSpacing)),
                    anchor: i < count ? .bottomLeading : .topLeading, proposal: .init(width: width, height: nil))
        }
    }
}
