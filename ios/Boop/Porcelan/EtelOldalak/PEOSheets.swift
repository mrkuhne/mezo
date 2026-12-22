import SwiftUI
import BoopCore
import BoopDesign

// The two sheets behind a meal's or a recipe's score (row 14, `mezo-r36n9.421.45`): one dimension in full, and the
// expected blood-sugar response. Every sentence comes from the old drawers' own builders (`scoreDimensionWhy`,
// `ScoreSubject.measures`, `GlucoseDrawerText`), so the two looks always say the same.

/// **One dimension in full** (the old `ScoreDimensionDetail`): its points as a bar, what it measures, why it got this,
/// the numbers behind it, where it comes from, how to lift it, and Atlas's note.
struct PEODimensionSheet: View {
    let entry: DimensionEntry
    let subject: ScoreSubject
    let isWeak: Bool
    let isStrong: Bool
    let tips: [MealImprove]
    let note: String?
    /// How sure the whole score is, 0…1.
    let confidence: Double?
    let close: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    private var hue: PCHue { isWeak ? .load : .food }

    /// How much of the score it gives and how much of the plate Atlas saw; nil when the score does not say.
    private var share: String? {
        guard let d = entry.dimension, d.weight > 0 || d.coverage != nil else { return nil }
        return [d.weight > 0 ? "A pontszám \(Int((d.weight * 100).rounded())) %-át adja." : nil,
                d.coverage.map { subject.seen($0).prefix(1).uppercased() + subject.seen($0).dropFirst() + "." }]
            .compactMap { $0 }.joined(separator: " ")
    }

    var body: some View {
        PCSheetPage(entry.name, closeLabel: "Kész", onClose: close) {
            PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: .food, lead: true) {
                VStack(alignment: .leading, spacing: 12) {
                    let layout = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
                    layout {
                        Text(entry.points.map(String.init) ?? "–").font(PCFont.number(40, .semibold, relativeTo: .largeTitle))
                            .foregroundStyle(PC.ink)
                        Text("/ 100").font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                        if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                        if isWeak { PCStatusPill("leggyengébb pontja", hue: .load).dynamicTypeSize(...DynamicTypeSize.accessibility1) }
                        else if isStrong { PCStatusPill("legerősebb pontja", hue: .recovery).dynamicTypeSize(...DynamicTypeSize.accessibility1) }
                    }
                    PCBar(fraction: Double(entry.points ?? 0) / 100, hue: hue, height: 9)
                    if let share {
                        Text(share)
                            .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(entry.name): " + (entry.points.map { "\($0) pont a százból" } ?? "nincs adat")
                                + (isWeak ? ", \(subject.weakest)" : isStrong ? ", \(subject.strongest)" : "")
                                + (share.map { ". \($0)" } ?? ""))
            block("Mit mér", subject.measures(entry.id))
            block("Miért ennyi", scoreDimensionWhy(entry, subject: subject))
            if let d = entry.dimension, d.points != nil {
                if d.macro != nil || !d.micros.isEmpty || d.nova != nil || !d.context.isEmpty { numbers(d) }
                if !d.contributors.isEmpty { sources(d) }
            }
            if !tips.isEmpty {
                section("Így javítható") {
                    PCTray {
                        ForEach(Array(tips.enumerated()), id: \.offset) { i, tip in
                            if i > 0 { PCRule(inset: 54) }
                            HStack(alignment: .top, spacing: 12) {
                                PCSymbol("sparkle").font(.body).foregroundStyle(PCHue.food.strong).frame(width: 26).accessibilityHidden(true)
                                Text(tip.text).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 16).padding(.vertical, 12)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
            if let note, !note.isEmpty { PCAtlasNote(text: note) }
            if let confidence, confidence > 0 {
                Text("Az egész értékelést \(Int((confidence * 100).rounded())) %-os biztonsággal adom.")
                    .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
            }
        }
        .environment(\.pcSkin, .etel)
    }

    private func block(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(PCFont.tile).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
            Text(text).font(PCFont.body).foregroundStyle(PC.ink2).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(PCFont.tile).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
            content()
        }
    }

    /// The envelope's own numbers: the macro shares against their targets, the micro limits, the NOVA stack, the day.
    private func numbers(_ d: ScoreDimension) -> some View {
        section("A számok") {
            PCWell(padding: 0) {
                VStack(spacing: 0) {
                    let rows = numberRows(d)
                    ForEach(Array(rows.enumerated()), id: \.offset) { i, r in
                        if i > 0 { PCRule(inset: 16) }
                        PEOFactRow(name: r.name, value: r.value, ref: r.ref, fraction: r.fraction, over: r.over, hue: hue)
                    }
                }
            }
        }
    }

    private struct NumberRow { let name: String; let value: String; let ref: String; let fraction: Double?; let over: Bool }

    private func numberRows(_ d: ScoreDimension) -> [NumberRow] {
        var out: [NumberRow] = []
        if let m = d.macro {
            for (name, ratio, target) in [("Fehérje", m.ratioP, m.targetP), ("Szénhidrát", m.ratioC, m.targetC), ("Zsír", m.ratioF, m.targetF)] {
                let share = macroShare(ratio)
                out.append(NumberRow(name: name, value: share.text, ref: "cél \(target)", fraction: share.fraction, over: false))
            }
        }
        for row in d.micros {
            out.append(NumberRow(name: row.name, value: row.value, ref: "a keret \(row.pct) %-a", fraction: Double(row.pct) / 100,
                                 over: row.status == "low" && row.pct > 100))
        }
        if let n = d.nova {
            for s in n.stack { out.append(NumberRow(name: "NOVA \(s.nova) · \(s.label)", value: "\(s.pct) %", ref: "", fraction: Double(s.pct) / 100, over: false)) }
        }
        for row in d.context { out.append(NumberRow(name: row.label, value: row.value, ref: "", fraction: nil, over: false)) }
        return out
    }

    /// Per ingredient, what each brought to this dimension.
    private func sources(_ d: ScoreDimension) -> some View {
        section("Honnan jön") {
            PCWell(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(d.contributors.enumerated()), id: \.offset) { i, src in
                        if i > 0 { PCRule(inset: 16) }
                        PEOFactRow(name: src.name, value: contributorAmount(src), ref: "", fraction: src.share, over: false, hue: hue)
                            .accessibilityLabel("\(src.name): \(contributorAmount(src)), az összes \(Int((src.share * 100).rounded())) százaléka")
                    }
                }
            }
        }
    }
}

/// One read-only number row: the name, the value (and its reference), a thin bar in one hue under it.
struct PEOFactRow: View {
    let name: String
    let value: String
    let ref: String
    let fraction: Double?
    let over: Bool
    let hue: PCHue
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 3)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
            layout {
                Text(name).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                if !typeSize.isAccessibilitySize { Spacer(minLength: 6) }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(value).font(PCFont.number(16, .semibold, relativeTo: .subheadline)).foregroundStyle(over ? PC.worseText : PC.ink)
                    if !ref.isEmpty { Text(ref).font(PCFont.footnote).foregroundStyle(PC.ink2) }
                    if over { PCStatusPill("felett", hue: .load) }
                }
            }
            if let fraction { PCBar(fraction: min(max(fraction, 0), 1), hue: over ? .load : hue, height: 6) }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([name, value, ref.isEmpty ? nil : ref, over ? "a keret felett" : nil].compactMap { $0 }.joined(separator: ", "))
    }
}

/// **The expected blood-sugar response** (the old `GlucoseDetail`): the band in a word and its line, the drawn shape,
/// the facts, what he will feel, what helps now and next time, and that it is an estimate.
struct PEOGlucoseSheet: View {
    let response: GlucoseResponse
    let coachTips: [GlucoseTip]?
    let close: () -> Void

    var body: some View {
        let text = GlucoseDrawerText(response, coachTips: coachTips)
        PCSheetPage("Vércukorhatás", closeLabel: "Kész", onClose: close) {
            PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: .food, lead: true) {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(text.title).font(PCFont.display(26, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                        Text(text.headline).font(PCFont.body).foregroundStyle(PC.ink2)
                    }
                    .accessibilityElement(children: .combine)
                    PEOGlucoseShape(level: response.level).frame(height: 132)
                    if !text.facts.isEmpty {
                        Text(text.facts.joined(separator: " · ")).font(PCFont.footnote).foregroundStyle(PC.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if let estimate = text.estimate { small(estimate) }
            group("Mit érzel majd", rows: zip(["bolt.fill", "clock", "fork.knife"], text.feel).map { ($0, $1) }, closing: text.meaning)
            group("Most", rows: [("leaf.fill", text.now)], closing: nil)
            if let next = text.next {
                group("Legközelebb így lesz laposabb", rows: next.steps.map { ("sparkle", $0) }, closing: next.closing)
            }
            small(text.disclaimer)
        }
        .environment(\.pcSkin, .etel)
    }

    private func small(_ t: String) -> some View {
        Text(t).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
    }

    private func group(_ title: String, rows: [(String, GlucoseTip)], closing: String?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(PCFont.tile).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
            PCTray {
                ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                    if i > 0 { PCRule(inset: 62) }
                    HStack(alignment: .top, spacing: 12) {
                        PCGlyphSeat(row.0, hue: .food, size: 34)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(row.1.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                            Text(row.1.body).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14).padding(.vertical, 12)
                    .accessibilityElement(children: .combine)
                }
            }
            if let closing { small(closing) }
        }
    }
}
