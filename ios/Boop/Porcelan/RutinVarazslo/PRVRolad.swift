import SwiftUI
import BoopCore
import BoopDesign

// MARK: - The way in: the intro, „Rólad" and the page that says what Atlas now knows

/// The first page: what a Rutin is, in one picture and one sentence; the five chapters as their clay marks.
struct PRVIntro: View {
    @Environment(\.prvMove) private var move
    @Environment(\.dynamicTypeSize) private var typeSize
    /// A short screen (the smallest iPhones) or the largest text: the marks would push the sentence under the button;
    /// the chapter bar on the next page shows the same parts.
    @State private var short = false
    var body: some View {
        PCShowPage(picture: "pc-ind-rutin", title: "Építsük fel együtt",
                   text: "4–8 hét, egy cél, egy edzésblokk. Ebből áll be az egész app.",
                   source: "Kb. 8–10 perc, bármikor félbehagyhatod.") {
            if !short && !typeSize.isAccessibilitySize { PRVChapterMarks() }
        } foot: {
            PCStepFoot("Kezdjük", action: move.next)
        }
        .onGeometryChange(for: Bool.self) { $0.size.height < 720 } action: { short = $0 }
    }
}

/// The five parts a Rutin sets, each with its own clay mark in its own colour.
struct PRVChapterMarks: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    private let parts: [PRVChapter] = [.rolad, .cel, .edzes, .etel, .alvas]
    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: typeSize.isAccessibilitySize ? 3 : 5)
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(parts, id: \.self) { c in
                VStack(spacing: 6) {
                    PCGlyphSeat(c.symbol, hue: c.hue, size: 48)
                    Text(c == .cel ? "Cél" : c.name).font(PCFont.label).foregroundStyle(PC.ink2).lineLimit(1).minimumScaleFactor(0.7)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Rólad, cél, edzés, étel és alvás")
    }
}

/// 1 · „Hogy állsz most?" What the profile holds, each row its editor (the Testadatok sheets of the new look).
struct PRVRolad: View {
    @Environment(RTModel.self) private var d
    @State private var editor: TDEditor?

    private struct Row: Identifiable {
        let id: String
        let symbol: String
        let value: String?
        let editor: TDEditor?
        var hint: String? = nil
    }

    private var rows: [Row] {
        let p = d.profile
        let birth = p?.birthDate.map { $0.replacingOccurrences(of: "-", with: ". ") + "." }
        return [Row(id: "Nem", symbol: "person.fill", value: p?.sex.map { $0 == "F" ? "Nő" : "Férfi" }, editor: .sex),
                Row(id: "Születési dátum", symbol: "calendar", value: birth, editor: .birth),
                Row(id: "Magasság", symbol: "ruler.fill", value: p?.heightCm.map { "\(rtNum($0)) cm" }, editor: .height),
                Row(id: "Súly", symbol: "scalemass.fill", value: d.weightKg.map { "\(rtDec($0)) kg" }, editor: nil,
                    hint: d.weightKg == nil ? nil : "A súlyod trendje, a Súly oldalról"),
                Row(id: "Testzsír", symbol: "drop.fill", value: p?.bodyFatPct.map { "\(rtNum($0)) %" }, editor: .bodyFat,
                    hint: "Vele pontosabb, de nélküle is megy")]
    }

    var body: some View {
        PRVStep(step: .rolad, title: "Hogy állsz most?", why: "Ebből számolom, mennyit éget a tested nyugalomban.") {
            VStack(spacing: 0) {
                let rows = rows
                ForEach(Array(rows.enumerated()), id: \.element.id) { i, r in
                    if i > 0 { PCRule(inset: 66) }
                    Button { editor = r.editor } label: {
                        PCShelfRow(symbol: r.symbol, hue: .recovery, title: r.id, opens: r.editor != nil) {
                            Text(r.value ?? (r.editor == nil ? "nincs mérés" : r.id == "Testzsír" ? "nincs megadva" : "Add meg"))
                                .font(PCFont.number(19, .semibold, relativeTo: .body))
                                .foregroundStyle(r.value == nil ? (r.id == "Testzsír" || r.editor == nil ? PC.ink3 : PC.worseText) : PC.ink)
                                .multilineTextAlignment(.trailing)
                        }
                    }
                    .buttonStyle(PCPress(tick: false))
                    .disabled(r.editor == nil)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(r.id): \(r.value ?? "nincs megadva")")
                    .accessibilityHint(r.editor != nil ? "Megnyitja a szerkesztőt" : (r.hint ?? ""))
                    .accessibilityAddTraits(r.editor != nil ? .isButton : [])
                }
            }
            .padding(.vertical, 4)
            .background { PCRaised(radius: PC.tileRadius) }
            if d.weightKg == nil {
                PCAtlasNote(text: "Mérj egyet a Súly oldalon; addig egy átlagos értékkel számolok, és az első mérés után pontosítok.")
            }
            Text("Az Egészség appból töltöttem ki, amit tudtam.").font(PCFont.footnote).foregroundStyle(PC.ink3)
        }
        .sheet(item: $editor) { e in
            if let store = d.body {
                PTDEditSheet(editor: e, store: store, healthFat: nil, onSaved: { _ in Task { await d.refresh() } })
                    .pcSheetStyle(e == .birth ? [.large] : [.medium, .large])
            }
        }
    }
}

/// Between „Rólad" and the goal: what Atlas now knows, as numbers of one size; a number he never gave stays away.
struct PRVIsmerlek: View {
    @Environment(RTModel.self) private var d
    @Environment(\.prvMove) private var move
    @Environment(RTWizardFlow.self) private var flow

    private var facts: [PRVFact] {
        // without his weight the burn is the model's fallback guess, not something Atlas knows: not shown as a fact
        var f = d.weightKg == nil ? [] : [PRVFact(symbol: "flame.fill", value: "\(prvK(d.bmr)) kcal", name: "Alapégetés")]
        if let fat = d.profile?.bodyFatPct, let w = d.weightKg {
            f.insert(PRVFact(symbol: "figure.stand", value: "\(rtDec(w * (1 - fat / 100))) kg", name: "Sovány tömeg"), at: 0)
            f.append(PRVFact(symbol: "drop.fill", value: "\(rtNum(fat)) %", name: "Testzsír"))
        }
        return f
    }

    var body: some View {
        PCShowPage(picture: "pc-ind-ismer", title: "Már ismerlek egy kicsit",
                   text: "Ezekből számolom, mennyit éget a tested. Most nézzük, hova akarsz eljutni.",
                   mark: PRVLines.mark(.ismerlek, lancaidOn: flow.lancaidOn()), onBack: move.back) {
            PRVFacts(facts: facts, hue: .recovery)
        } foot: {
            PCStepFoot("Tovább", action: move.next)
        }
    }
}

/// One number with the clay mark that names it (the name is spoken, not printed under the number).
struct PRVFact: Identifiable {
    let symbol: String
    let value: String
    let name: String
    var id: String { name }
}

/// A few numbers in one sunken well, one per line: its clay mark and name on the left, number and unit on the right.
struct PRVFacts: View {
    let facts: [PRVFact]
    let hue: PCHue
    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(facts.enumerated()), id: \.element.id) { i, f in
                if i > 0 { PCRule(inset: 0) }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { mark(f); name(f); Spacer(minLength: 8); value(f) }
                    VStack(alignment: .leading, spacing: 4) { HStack(spacing: 10) { mark(f); name(f) }; value(f) }
                }
                .padding(.vertical, 12)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(f.name): \(f.value)")
            }
        }
        .padding(.horizontal, 16)
        .background { PCPressed(radius: PC.wellRadius) }
    }
    private func mark(_ f: PRVFact) -> some View { PCSymbol(f.symbol, size: 22).foregroundStyle(hue.text) }
    private func name(_ f: PRVFact) -> some View { Text(f.name).font(PCFont.body).foregroundStyle(PC.ink2) }
    private func value(_ f: PRVFact) -> some View {
        Text(f.value).font(PCFont.number(20, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
    }
}
