import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the closing report (`MezoReportPage`'s new face): the result, what Atlas makes of it, the weeks'
// plan against what he did, his strength, his own words. A part the report does not carry is left out.

extension MezoReportPage {
    var porcelainFace: some View {
        PMcPage(title: "Zárójelentés", onBack: onBack) {
            EmptyView()
        } content: {
            switch model.phase {
            case .loading: PMcLoading()
            case .failed(let e): PAloldalRetry(text: MezociklusokModel.message(e)) { Task { await model.load(blockId: blockId) } }
            case .ready: if let r = model.report { pContent(r) }
            }
        } foot: { EmptyView() }
    }

    @ViewBuilder private func pContent(_ r: WireReport) -> some View {
        pLead(r)
        PZarasSection("Atlas értékelése", icon: "sparkles") {
            if case .pending = model.aiState {
                PCWriting("Atlas még írja, pár perc és itt lesz", hue: PMc.hue)
            } else {
                pWords(pAtlas.0, quiet: pAtlas.1)
            }
        }
        let weeks = mezoReportWeeks(r)
        if !weeks.isEmpty {
            PZarasSection("Terv és valóság", icon: "flag.fill", line: pWeeksLine(weeks)) { PMcReportBars(weeks: weeks).padding(.vertical, PC.tilePadding) }
        }
        let lifts = (r.strength ?? []).filter { $0.deltaKg != nil }
        if !lifts.isEmpty {
            PZarasSection("Erő", icon: "trophy.fill", line: pStrengthLine(lifts)) { pLifts(Array(lifts.prefix(6)), medals: Set((r.records?.top ?? []).map(\.exerciseName))) }
        }
        if let own = r.selfEval?.trimmingCharacters(in: .whitespacesAndNewlines), !own.isEmpty {
            PZarasSection("A te értékelésed", icon: "book.fill") { pWords(own, quiet: false) }
        }
    }

    // MARK: lead

    private func pLead(_ r: WireReport) -> some View {
        PCSceneCard(hue: PMc.hue, scene: "kesz", object: "pc-obj-edzes", fallback: "dumbbell.fill", height: 214) {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    if let pct = r.adherence?.completionPct {
                        Text("\(pct) %").font(PCFont.number(44, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    }
                    if let done = r.adherence.map(PMcWords.result), !done.isEmpty {
                        Text(done.joined(separator: ", ")).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Text(PMc.title(r.title ?? "Mezociklus")).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                let range = mezoRangeText(r.startDate, r.endDate)
                if !range.isEmpty { Text(range).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true) }
                if let medals = r.records?.medalCount, medals > 0 {
                    HStack(spacing: 6) {
                        PCSymbol("medal.fill", size: 22).accessibilityHidden(true)
                        Text("\(medals) új rekord").font(PCFont.bodyStrong).foregroundStyle(PEleje.goldText)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: words

    private var pAtlas: (String, Bool) {
        switch model.aiState {
        case .pending: ("Atlas még írja, pár perc és itt lesz.", true)
        case .ready(let text): (PEdzesText.atlas(text), false)
        case .off: ("Atlas értékelése ki van kapcsolva, ezért ehhez nem írt.", true)
        case .failed: ("Atlas most nem tudta megírni az értékelést.", true)
        }
    }

    private func pWords(_ text: String, quiet: Bool) -> some View {
        Text(text).font(PCFont.body).foregroundStyle(quiet ? PC.ink2 : PC.ink).lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 16)
    }

    // MARK: weeks and strength in words

    private func pWeeksLine(_ weeks: [MezoReportWeek]) -> String {
        let done = weeks.reduce(0) { $0 + $1.actual }, plan = weeks.reduce(0) { $0 + $1.planned }
        guard plan > 0 else { return "\(done) sorozatot csináltál meg." }
        return "\(done) sorozat kész a tervezett \(plan)-\(evesBolBol(plan)). A halvány oszlop a terv, a színes az, amit megcsináltál."
    }

    private func pStrengthLine(_ lifts: [WireReport.Strength]) -> String {
        let up = lifts.filter { ($0.deltaKg ?? 0) > 0 }.count
        return up == 0 ? "Az első és az utolsó legnehezebb sorozatod között." : "\(up) gyakorlatban erősebb lettél."
    }

    @ViewBuilder private func pLifts(_ lifts: [WireReport.Strength], medals: Set<String>) -> some View {
        let top = lifts.compactMap { $0.deltaKg.map(abs) }.max() ?? 1
        ForEach(Array(lifts.enumerated()), id: \.offset) { i, s in
            let d = s.deltaKg ?? 0
            if i > 0 { PCRule(inset: 0) }
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(s.exerciseName).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    if medals.contains(s.exerciseName) { PCSymbol("medal.fill", size: 20).accessibilityLabel("rekord") }
                    Spacer(minLength: 8)
                    Text(PMc.delta(d)).font(PCFont.number(18, .semibold, relativeTo: .headline))
                        .foregroundStyle(d < 0 ? PC.worseText : PC.ink)
                }
                PCBar(fraction: top > 0 ? abs(d) / top : 0, hue: d < 0 ? .neutral : PMc.hue, height: 8).accessibilityHidden(true)
                if let line = pLift(s) { Text(line).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true) }
            }
            .padding(.vertical, 14)
            .accessibilityElement(children: .combine)
        }
    }

    /// „80 kg volt, a végén 85 kg, 8 ismétléssel".
    private func pLift(_ s: WireReport.Strength) -> String? {
        guard let a = s.firstTopKg, let b = s.lastTopKg else { return nil }
        return "Az elején \(nkKg(a)), a végén \(nkKg(b))" + (s.lastTopReps.map { ", \($0) ismétléssel." } ?? ".")
    }
}

/// Each week: the plan as a pressed-in column, what he did filled in it.
struct PMcReportBars: View {
    let weeks: [MezoReportWeek]
    var body: some View {
        let top = Double(max(1, weeks.map { max($0.planned, $0.actual) }.max() ?? 1))
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(weeks) { w in
                VStack(spacing: 6) {
                    Text("\(w.actual)").font(PCFont.number(14, .semibold, relativeTo: .footnote)).foregroundStyle(PC.ink)
                    ZStack(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(PC.load.opacity(0.2))
                            .frame(height: max(10, CGFloat(Double(w.planned) / top) * 110))
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(LinearGradient(colors: [PC.warm, PC.load], startPoint: .top, endPoint: .bottom))
                            .frame(height: max(w.actual > 0 ? 6 : 0, CGFloat(Double(w.actual) / top) * 110))
                    }
                    Text("\(w.week). hét").font(PCFont.footnote).foregroundStyle(PC.ink2).lineLimit(1).minimumScaleFactor(0.6)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(w.week). hét: \(w.actual) sorozat a tervezett \(w.planned)-\(evesBolBol(w.planned))")
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}
