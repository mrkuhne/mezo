import SwiftUI
import BoopCore
import BoopDesign

// Mezociklus (rebuild row 21): the weeks as columns he can press (which one is light) with the length beside them, then
// the training style, how long a session may last, and the two switches. The rules are `BlockDraft`'s.

struct PBlokkMezo: View {
    let model: BlockBuilderModel
    /// The Rutin wizard: the length comes from the Cél step, so the weeks are only shown.
    let fixedWeeks: Int?
    /// Leaving „Két sorozat bukásig" keeps every exercise at its two sets: he is asked before.
    @State private var leavingAllout: BlockStyle?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: PC.groupGap) {
            PBlokkWeeks(model: model, fixedWeeks: fixedWeeks)
            style
            if fixedWeeks == nil { minutes }
            switches
        }
        .confirmationDialog("A sorozatok kettőn maradnak", isPresented: Binding(get: { leavingAllout != nil }, set: { if !$0 { leavingAllout = nil } }),
                            titleVisibility: .visible) {
            Button("Váltok") { if let s = leavingAllout { withAnimation(reduceMotion ? nil : .snappy) { model.draft?.style = s } }; leavingAllout = nil }
            Button("Mégsem", role: .cancel) { leavingAllout = nil }
        } message: {
            Text("A „Két sorozat bukásig” módban minden gyakorlat két sorozatos. Váltás után is kettőn maradnak; a Napok résznél vagy az „Igazítsd a sávba” gombbal emelheted vissza őket.")
        }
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
        .sensoryFeedback(.selection, trigger: model.draft?.style)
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
        .sensoryFeedback(.selection, trigger: model.minutesTarget)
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The weeks already started: they keep their phase and are never cut. 0 for a template and a planned run.
    private var started: Int { model.isTemplate ? 0 : (model.draft?.startedWeek ?? 0) }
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
                            PCRoundButton("minus", label: "Egy héttel kevesebb") { change(to: draft.weeks - 1, from: draft, range: range) }
                                .opacity(draft.weeks > range.lowerBound ? 1 : 0.45)
                            PCRoundButton("plus", label: "Egy héttel több") { change(to: draft.weeks + 1, from: draft, range: range) }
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
            .sensoryFeedback(.selection, trigger: draft.weeks)
            .confirmationDialog("Ez legyen a könnyítő hét?", isPresented: Binding(get: { lightAsk != nil }, set: { if !$0 { lightAsk = nil } }),
                                titleVisibility: .visible, presenting: lightAsk) { w in
                Button("A \(w). hét legyen könnyítő") { setLight(w, draft: draft) }
                if draft.lightWeek != nil { Button("Ne legyen könnyítő hét") { setLight(nil, draft: draft) } }
                Button("Mégsem", role: .cancel) {}
            } message: { _ in Text("A hátralévő hetek terhelése ehhez igazodik.") }
        }
    }

    private func columns(_ draft: BlockDraft) -> some View {
        let path = model.evaluation?.path ?? []
        let peak = CGFloat(max(1, path.map(\.total).max() ?? 1))
        let n = max(1, draft.weeks)
        return HStack(alignment: .bottom, spacing: n > 8 ? 3 : 6) {
            ForEach(1...n, id: \.self) { w in
                let p = path.first { $0.week == w }
                let light = w == draft.lightWeek
                let locked = w <= started
                Button {
                    if locked { note = "A már elkezdett hetek nem változnak." }
                    else if lightSpent { note = "A könnyítő hét már megvolt vagy most tart, ebben a mezociklusban nem lehet másik." }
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
                        Text("\(w).").font(.system(.footnote, design: .rounded).weight(.semibold)).foregroundStyle(w == started ? PBlokk.hue.text : PC.ink2)
                            .lineLimit(1).minimumScaleFactor(0.6)
                        Text(light ? "Könnyű" : PBlokkText.phase(p?.phase ?? "")).font(.system(.caption2, design: .rounded)).foregroundStyle(PC.ink3)
                            .lineLimit(1).minimumScaleFactor(0.55)
                    }
                    .frame(maxWidth: .infinity).contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .disabled(fixedWeeks != nil)
                .accessibilityLabel(label(w, p, light: light, locked: locked, techniques: draft.techniquesEnabled))
                .accessibilityHint(locked || fixedWeeks != nil ? "" : "Koppints, hogy könnyítő hét legyen")
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func label(_ w: Int, _ p: WirePathWeek?, light: Bool, locked: Bool, techniques: Bool) -> String {
        var parts = ["\(w). hét"]
        if let p {
            parts += [light ? "könnyítő" : PBlokkText.phase(p.phase), "\(p.total) sorozat"]
            if PBlokkText.techniqueWeek(p, enabled: techniques) { parts.append("technikákkal") }
        }
        if locked { parts.append("elkezdett, zárt") }
        return parts.joined(separator: ", ")
    }

    private func hint(_ draft: BlockDraft, range: ClosedRange<Int>) -> String {
        if fixedWeeks != nil { return "Pontosan addig tart, ameddig a Rutinod. A hosszát a Cél lépésnél állítod." }
        var lines = [started > 0 ? "Az elkezdett hetek zárva vannak. Koppints egy későbbire, ha az legyen a könnyű hét."
                                 : "Koppints arra a hétre, amelyik könnyű legyen. A Hangsúly izmok addig hétről hétre nőnek."]
        // Said before he saves: a longer block can run into the next planned one; the server decides.
        if !model.isTemplate, let original = model.original, draft.weeks > original.weeks {
            lines.append("Ha az új vég belecsúszik a következő tervezett mezociklusodba, a mentés nem engedi; akkor rövidíts, vagy told el azt.")
        }
        return lines.joined(separator: " ")
    }

    private func change(to weeks: Int, from draft: BlockDraft, range: ClosedRange<Int>) {
        guard range.contains(weeks) else {
            note = weeks < range.lowerBound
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
