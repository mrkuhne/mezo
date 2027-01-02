import SwiftUI
import BoopCore
import BoopDesign

// MARK: - The end: what he approves, the one approve, the loader and the finale

/// 22 · „Így néz ki a Rutinod" Everything he chose, read before it starts. On top the Rutin's one coloured card (the
/// goal, its length and days, the week's days with their energy); under it the parts as rows, each back to its step.
struct PRVJovahagy: View {
    @Environment(RTModel.self) private var d
    @Environment(HabitStore.self) private var szokasok: HabitStore?
    @Environment(RTWizardFlow.self) private var flow
    @Environment(\.prvMove) private var move
    @Environment(\.dynamicTypeSize) private var typeSize

    private struct Row: Identifiable {
        let symbol: String
        let hue: PCHue
        let title: String
        let line: String
        let step: RutinStep
        var id: String { title }
    }

    private var rows: [Row] {
        let kcals = (0..<7).map { d.dayKcal($0) }
        let mode = ["minden nap ugyanannyi", "napokhoz igazítva", "erősen napokhoz igazítva"][RTModel.modes.firstIndex(of: d.draft.nutritionMode) ?? 1]
        let g = d.styleGrams(d.macroStyle)
        let short = ["creatine": "kreatin", "vitd": "D-vitamin", "omega3": "omega-3", "caffeine": "koffein"]
        let supps = d.activeSupplements.compactMap { short[$0.key] } + d.ownSupplements.filter(\.on).map { String($0.key.dropFirst(4)) }
        let avoid = d.excluded.sorted().compactMap { RTModel.sensitivityNames[$0]?.lowercased() }
        let block = d.draft.gymDays.isEmpty ? "Még nincs edzésnap"
            : d.draft.needsProgramme ? "Válassz edzésprogramot, heti \(d.draft.gymDays.count) nap"
            : "\(d.draft.blockName ?? "Edzésblokk"), heti \(d.draft.gymDays.count) nap"
        let weeks = !d.draft.needsProgramme && d.draft.alternates ? ", váltott hetek" : ""
        var r = [
            Row(symbol: "flame.fill", hue: .food, title: PRVLines.kcalLine(kcals), line: "\(rtNum(d.protein)) g fehérje, \(mode)", step: .hatas),
            Row(symbol: "chart.bar.fill", hue: .food, title: "Arány: \(rtStyleName(d.macroStyle))",
                line: "fehérje \(rtNum(g.p)) g, szénhidrát \(rtNum(g.c)) g, zsír \(rtNum(g.f)) g", step: .arany),
            Row(symbol: "dumbbell.fill", hue: .load, title: block,
                line: "\(["Kiegyensúlyozott", "Volumen", "Erő"][d.style]), \(d.draft.sessionMinutes) perc" + weeks + (d.volley > 0 ? ", mellette \(d.volley) sport" : ""),
                step: d.draft.needsProgramme ? .hangsuly : .program),
            Row(symbol: "fork.knife", hue: .food, title: "\(d.meals) étkezés, heti menü",
                line: ([d.pickedRecipes.isEmpty ? "Atlas választ receptet" : "\(d.pickedRecipes.count) recept"] + (avoid.isEmpty ? [] : ["kerülöd: " + avoid.joined(separator: ", ")])).joined(separator: ", "),
                step: .receptek),
            Row(symbol: "pills.fill", hue: .food, title: supps.isEmpty ? "Nincs kiegészítő" : "\(supps.count) kiegészítő", line: supps.joined(separator: ", "), step: .kiegeszitok),
            Row(symbol: "moon.fill", hue: .lavender, title: "\(d.sleepText) alvás", line: "\(d.bedtime) – \(rtTime(d.wake))", step: .alvas),
        ]
        if flow.lancaidOn() {
            let l = RTJovahagy.lancaidLine(d.draft, store: szokasok)
            r.append(Row(symbol: "sun.horizon.fill", hue: .recovery, title: l.0, line: l.1, step: .lancaid))
        }
        return r
    }

    var body: some View {
        PRVStep(step: .jovahagy, title: "Így néz ki a Rutinod", why: PRVLines.approveMeans(d.draft, today: d.clock())) {
            PRVRutinLead()
            VStack(spacing: 0) {
                let rows = rows
                ForEach(Array(rows.enumerated()), id: \.element.id) { i, r in
                    if i > 0 { PCRule(inset: 56) }
                    Button { move.go(r.step) } label: {
                        PCShelfRow(symbol: r.symbol, hue: r.hue, title: r.title, line: r.line.isEmpty ? nil : r.line, opens: true)
                    }
                    .buttonStyle(PCPress())
                    .accessibilityHint("Visszavisz ehhez a lépéshez")
                }
            }
            .padding(.vertical, 4)
            .background { PCRaised(radius: PC.tileRadius) }
        } foot: {
            PRVFoot(step: .jovahagy, title: typeSize.isAccessibilitySize ? PRVLines.approveShort(d.draft) : PRVLines.approveTitle(d.draft, today: d.clock()))
        }
    }
}

/// The Rutin's lead card: the goal and its weeks, the days it runs, and the week as seven marks with each day's energy.
struct PRVRutinLead: View {
    @Environment(RTModel.self) private var d
    var body: some View {
        let start = d.draft.startDate(today: d.clock(), calendar: .current)
        PCWell(padding: 18, tint: .recovery, lead: true) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    PCGlyphSeat(prvGoals[d.goal].symbol, hue: .recovery, size: 46)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(d.draft.goal.title) · \(d.draft.weeks) hét").font(PCFont.display(22, .semibold, relativeTo: .title2))
                            .foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        Text(PRVLines.range(start: start, weeks: d.draft.weeks)).font(PCFont.bodyStrong).foregroundStyle(PCHue.recovery.text)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
                PRVWeekMarks()
            }
        }
    }
}

/// The week as seven marks: training rose, sport blue, both a rose mark with a blue dot, rest an empty groove; each
/// day's energy small under it when the days differ.
struct PRVWeekMarks: View {
    @Environment(RTModel.self) private var d
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<7, id: \.self) { i in
                let kind = d.dayKind(i)
                VStack(spacing: 5) {
                    Text(rtDays[i]).font(PCFont.label).foregroundStyle(PC.ink2)
                    ZStack {
                        Circle().fill(kind == "Edzés" || kind == "Dupla" ? PCHue.load.strong : kind == "Sport" ? PCHue.sky.strong : PC.well)
                        if kind == "Edzés" || kind == "Dupla" { PCSymbol("dumbbell.fill", size: 12).foregroundStyle(.white) }
                        if kind == "Sport" { PCSymbol("figure.volleyball", size: 12).foregroundStyle(.white) }
                        if kind == "Dupla" { Circle().fill(PCHue.sky.strong).frame(width: 10, height: 10).offset(x: 11, y: -11) }
                    }
                    .frame(width: 30, height: 30)
                    // the same energy every day is the row's one number: written once, not seven times
                    if !typeSize.isAccessibilitySize, Set((0..<7).map { prvK(d.dayKcal($0)) }).count > 1 {
                        Text(prvK(d.dayKcal(i))).font(PCFont.number(10, .semibold, relativeTo: .caption2)).foregroundStyle(PC.ink2)
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(rtDayNames[i]): \(kind.lowercased()), \(prvK(d.dayKcal(i))) kilokalória")
            }
        }
    }
}

/// While the one approve runs: what is being set, row by row, ticked as it goes; then the finale. No way back here.
struct PRVBuilding: View {
    @Environment(RTModel.self) private var d
    @Environment(RTWizardFlow.self) private var flow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pct = 0.0

    var body: some View {
        let phases = PRVLines.building(blockName: d.draft.blockName, weeks: d.draft.weeks, recipes: d.pickedRecipes.count)
        PCStepPage("Építem a Rutinod", scene: "tervez") {
            PCBar(fraction: pct, hue: .recovery, height: 10)
                .accessibilityElement().accessibilityLabel("Haladás").accessibilityValue("\(Int(pct * 100)) százalék")
            VStack(spacing: 0) {
                ForEach(Array(phases.enumerated()), id: \.offset) { i, p in
                    let done = pct >= Double(i + 1) / Double(phases.count)
                    let active = !done && pct >= Double(i) / Double(phases.count)
                    if i > 0 { PCRule(inset: 56) }
                    PCShelfRow(symbol: p.symbol, hue: done || active ? p.hue : .neutral, title: p.title, line: p.line) {
                        if done {
                            PCSymbol("checkmark").font(.caption.weight(.bold)).foregroundStyle(PC.onAction)
                                .frame(width: 24, height: 24).background(Circle().fill(PC.action))
                        } else if active {
                            ProgressView().controlSize(.small)
                        }
                    }
                    .opacity(done || active ? 1 : 0.45)
                    .accessibilityElement(children: .combine)
                    .accessibilityValue(done ? "kész" : active ? "folyamatban" : "")
                }
            }
            .padding(.vertical, 4)
            .background { PCPressed(radius: PC.tileRadius) }
        } foot: {
            EmptyView()
        }
        .environment(\.pcStepClose, nil)
        .task {
            for i in 1...100 {
                try? await Task.sleep(for: .milliseconds(i % 17 == 0 ? 180 : 38))
                if reduceMotion { pct = Double(i) / 100 } else { withAnimation(.linear(duration: 0.05)) { pct = Double(i) / 100 } }
            }
            try? await Task.sleep(for: .milliseconds(500))
            flow.loaderDone()
        }
        .pcHaptic(.success, trigger: pct >= 1) { _, now in now }
    }
}

/// The finale: what is now set, ticked; one way on.
struct PRVKesz: View {
    let done: () -> Void
    @Environment(RTModel.self) private var d
    @State private var shown = false
    var body: some View {
        let start = d.draft.startDate(today: d.clock(), calendar: .current)
        let lines = PRVLines.finale(blockBuilt: d.blockBuilt, startToday: d.draft.startsToday(d.clock()), recipes: !d.draft.allowedRecipeIds.isEmpty,
                                    sleep: d.sleepText, supplements: d.draft.supplements.contains(where: \.on))
        PCStepPage("Kész a Rutinod", why: PRVLines.finaleText(d.draft, start: start, today: d.clock()), scene: "siker") {
            VStack(spacing: 0) {
                ForEach(Array(lines.enumerated()), id: \.offset) { i, l in
                    if i > 0 { PCRule(inset: 52) }
                    HStack(spacing: 12) {
                        PCSymbol("checkmark").font(.caption.weight(.bold)).foregroundStyle(PC.onAction)
                            .frame(width: 26, height: 26).background(Circle().fill(PC.action)).accessibilityHidden(true)
                        Text(l).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 12)
                }
            }
            .padding(.vertical, 4)
            .background { PCPressed(radius: PC.tileRadius) }
        } foot: {
            PCStepFoot("Irány a Ma", action: done)
        }
        .environment(\.pcStepClose, nil)
        .onAppear { shown = true }
        .pcHaptic(.success, trigger: shown) { _, now in now }
    }
}
