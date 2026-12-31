import SwiftUI
import BoopCore
import BoopDesign

// What an exercise's three numbers do to the plan, live, and what would fit it best (owner 2026-12-23). The words and
// the rules are `PlanAdvisor`'s; this file only reads the model for it and draws.

extension BlockBuilderModel {
    /// The advisor's view of one row of the draft; nil when the row is gone.
    func advisorContext(_ rowId: String) -> AdvisorContext? {
        guard let draft, let at = draft.locate(rowId) else { return nil }
        let e = draft.days[at.day].exercises[at.index]
        let m = e.judged && !isCustom ? muscle(e.muscle) : nil
        let edits = m != nil && indicesFresh ? applicableEdits(e.muscle) : []
        let mine = edits.filter { $0.dayIndex == at.day && $0.exerciseIndex == at.index }.reduce(0) { $0 + $1.delta }
        let other = edits.first { !($0.dayIndex == at.day && $0.exerciseIndex == at.index) }.flatMap { o -> String? in
            guard draft.days.indices.contains(o.dayIndex), draft.days[o.dayIndex].exercises.indices.contains(o.exerciseIndex) else { return nil }
            return "\(draft.days[o.dayIndex].exercises[o.exerciseIndex].name), \(draft.days[o.dayIndex].name.lowercased())"
        }
        let heavy = isCustom ? nil : (m?.consecutiveHeavy ?? []).compactMap { h -> String? in
            let i = h.dayIndex == at.day ? h.nextDayIndex : h.nextDayIndex == at.day ? h.dayIndex : nil
            return i.flatMap { draft.days.indices.contains($0) ? draft.days[$0].name : nil }
        }.first
        // By the catalogue row, else by the name: a row he added himself has no catalogue id.
        // One row is looked up, not the whole finder list: this runs on every step of the drawer.
        let row = catalogList.first { $0.id == e.catalogId } ?? catalogList.first { $0.name == e.name }
        let item = row.flatMap(FinderItem.init)
        var seen: Set<String> = [e.muscle]
        // An A–B block counts one week at a time: the week this row stands in.
        let week = draft.indices(in: draft.days[at.day].week)
        return AdvisorContext(
            exercise: e, dayIndex: week.firstIndex(of: at.day) ?? at.day, days: week.map { draft.days[$0] }, tier: draft.tier(e.muscle), style: e.ownStyle ?? draft.style,
            band: m.map { $0.band.low...max($0.band.low, $0.band.high) }, proposed: mine, proposedElsewhere: other,
            proposedOnLockedDay: m != nil && indicesFresh && proposalOnlyOnLockedDay(e.muscle),
            techniquesActive: draft.style != nil && draft.techniquesEnabled,
            minutes: day(at.day)?.minutesEstimate, minutesTarget: isCustom ? nil : minutesTarget, deficit: evaluation?.deficit ?? false,
            sportLoads: !isCustom && (day(at.day)?.sportSameDay ?? false) && draft.sportGroups.contains(e.muscle),
            heavyNeighbour: heavy, last: item.flatMap { finderHistory.of($0.id)?.last },
            helpers: (item?.secondary ?? []).map(coarseMuscle).filter { seen.insert($0).inserted }.map { SubMuscles.groupName($0).lowercased() })
    }
}

/// The effects of the numbers above, each with its own icon; the first one with the muscle's band.
struct PBlokkEffects: View {
    let effects: [PlanAdvisor.Effect]
    let context: AdvisorContext
    let stale: Bool
    /// The numbers are also what Atlas would set; otherwise the head only says what stands under it.
    let fits: Bool

    var body: some View {
        let count = effects.filter(\.attention).count
        PCTile {
            VStack(alignment: .leading, spacing: 16) {
                Text(count == 0 ? (fits ? "Jól illik a tervedbe" : "Ezt teszi a terveddel") : count == 1 ? "Egy dologra figyelj" : "\(count) dologra figyelj")
                    .font(PCFont.tile).foregroundStyle(count > 0 ? PC.worseText : fits ? PCHue.recovery.text : PC.ink).accessibilityAddTraits(.isHeader)
                    .contentTransition(.opacity)
                ForEach(effects) { row($0) }
                if stale { Text("Most nem tudom frissíteni a perceket és a sávot.").font(PCFont.footnote).foregroundStyle(PC.ink2) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func row(_ e: PlanAdvisor.Effect) -> some View {
        HStack(spacing: 12) {
            PCGlyphSeat(PBlokkText.symbol(e.topic), hue: PBlokk.hue, size: 34)
            VStack(alignment: .leading, spacing: 4) {
                Text(e.title).font(PCFont.bodyStrong).foregroundStyle(e.attention ? PC.worseText : PC.ink).contentTransition(.numericText())
                if e.topic == .week, let b = context.band {
                    PBlokkBand(value: context.weekSets, low: b.lowerBound, high: b.upperBound, inside: b.contains(context.weekSets)).padding(.vertical, 2)
                }
            }
            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Atlas's own three numbers with the reasons and one button; when they are already set, it says why they are good.
struct PBlokkAdviceCard: View {
    let advice: ExerciseAdvice
    let exercise: DraftExercise
    /// A newer answer is on its way.
    let waits: Bool
    let apply: () -> Void

    var body: some View {
        let fits = advice.matches(exercise)
        PCWell(padding: 18, radius: PC.tileRadius, tint: .action, lead: true) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    PCAtlasMark(size: 26)
                    Text(fits ? "Szerintem ez így jó" : "Atlas ajánlja").font(PCFont.label).foregroundStyle(PC.actionText).accessibilityAddTraits(.isHeader)
                }
                if !fits { PBlokkNumbers(sets: advice.sets, repMin: advice.repMin, repMax: advice.repMax, reserve: advice.reserve) }
                ForEach(advice.reasons, id: \.self) { r in Text(r).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true) }
                if !fits { PBlokkWordButton("Beállítom", filled: true, action: apply).disabled(waits) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// „4 sorozat · 6–8 ismétlés · 2 tartalék": three pressed-in pills, each in its own colour, under each other when large.
struct PBlokkNumbers: View {
    let sets: Int
    let repMin: Int
    let repMax: Int
    let reserve: Int
    /// The ones he set himself get the dot, the ones over a limit the warning colour.
    var own: Set<String> = []
    var warn: Set<String> = []

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { pills }
            VStack(alignment: .leading, spacing: 6) { pills }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var pills: some View {
        pill("\(sets)", "sorozat", "workingSets", PBlokk.setsHue)
        pill(repMin == repMax ? "\(repMin)" : "\(repMin)–\(repMax)", "ismétlés", "repRange", PBlokk.repsHue)
        pill("\(reserve)", "tartalék", "targetRir", PBlokk.reserveHue)
    }

    private func pill(_ v: String, _ w: String, _ key: String, _ hue: PCHue) -> some View {
        let tone = warn.contains(key) ? PC.worseText : hue.text
        return HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(v).font(PCFont.number(18, .semibold, relativeTo: .title3)).contentTransition(.numericText())
            Text(w).font(PCFont.footnote)
            if own.contains(key) { Circle().fill(tone).frame(width: 5, height: 5).alignmentGuide(.firstTextBaseline) { $0[.bottom] + 3 } }
        }
        .foregroundStyle(tone)
        .lineLimit(1).fixedSize()
        .padding(.horizontal, 9).padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background { PCPressed(radius: 16, tint: hue) }
    }
}

/// The drawer's three numbers in one card, each with its own minus and plus: big targets, the effects right under them.
struct PBlokkStepRow: View {
    let label: String
    let hue: PCHue
    let value: String
    let down: () -> Void
    let up: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { name; Spacer(minLength: 8); steps }
            VStack(alignment: .leading, spacing: 8) { name; steps }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label).accessibilityValue(value)
        .accessibilityAdjustableAction { $0 == .increment ? up() : down() }
    }

    private var name: some View { Text(label).font(PCFont.bodyStrong).foregroundStyle(PC.ink) }
    private var steps: some View {
        HStack(spacing: 6) {
            PCRoundButton("minus", label: "Kevesebb", size: 44, action: down)
            Text(value).font(PCFont.number(24, .semibold, relativeTo: .title2)).foregroundStyle(hue.text)
                .lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText())
                .padding(.horizontal, 8).frame(minWidth: 92, minHeight: 44)
                .background { PCPressed(radius: 16, tint: hue) }
            PCRoundButton("plus", label: "Több", size: 44, action: up)
        }
    }
}
