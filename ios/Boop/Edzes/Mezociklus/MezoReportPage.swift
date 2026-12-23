import SwiftUI
import BoopCore
import BoopDesign

/// The zárójelentés as graphics (mezo-r36n9.177, spike `MezoReportSpike`): the frozen report the server wrote at the
/// close — planned against done per week, the adherence ring, strength up and down, his own words and Boop's, which
/// it polls for while Boop is still writing (stopped when the page goes).
struct MezoReportPage: View {
    let blockId: String
    let hue: Hue
    let onBack: () -> Void
    @State var model: MezoReportModel

    init(blockId: String, plan: PlanClient, hue: Hue, onBack: @escaping () -> Void) {
        self.blockId = blockId
        self.hue = hue
        self.onBack = onBack
        _model = State(initialValue: MezoReportModel(client: plan))
    }

    @ViewBuilder private var face: some View {
        if PorcelanLook.on { porcelainFace } else { classicFace }
    }

    @ViewBuilder private var classicFace: some View {
        let r = model.report
        VKFlowFrame(tone: .terheles, crumb: "Mezociklusaim", eyebrow: eyebrow(r), title: r?.title ?? "Zárójelentés",
                    sub: r.map(mezoReportSentence) ?? "", onBack: onBack, page: true) {
            switch model.phase {
            case .loading:
                VKBlockState(title: "Zárójelentés")
            case .failed(let e):
                VKBlockState(title: "Zárójelentés", failed: MezociklusokModel.message(e),
                             retry: { Task { await model.load(blockId: blockId) } })
            case .ready:
                if let r { content(r) }
            }
        }
    }

    var body: some View {
        face
        .task { await model.load(blockId: blockId) }
        .onDisappear { model.stop() }
    }

    private func eyebrow(_ r: WireReport?) -> String {
        let range = mezoRangeText(r?.startDate, r?.endDate)
        return range.isEmpty ? "Zárójelentés" : "Zárójelentés · \(range)"
    }

    @ViewBuilder private func content(_ r: WireReport) -> some View {
        hero(r)

        let weeks = mezoReportWeeks(r)
        if !weeks.isEmpty {
            VKGlassCard {
                VStack(alignment: .leading, spacing: 14) {
                    VKMezoHead(icon: "chart.bar.fill", title: "A hetek: terv és valóság") { EmptyView() }
                    weekBars(weeks)
                }
            }
        }
        let lifts = (r.strength ?? []).filter { $0.deltaKg != nil }
        if !lifts.isEmpty {
            VKGlassCard {
                VStack(alignment: .leading, spacing: 14) {
                    VKMezoHead(icon: "dumbbell.fill", title: "Erő") { EmptyView() }
                    let top = lifts.compactMap { $0.deltaKg.map(abs) }.max() ?? 1
                    let medals = Set((r.records?.top ?? []).map(\.exerciseName))
                    VStack(spacing: 14) {
                        ForEach(Array(lifts.prefix(6).enumerated()), id: \.offset) { _, s in
                            gain(s, top: top, record: medals.contains(s.exerciseName))
                        }
                    }
                }
            }
        }
        if let own = r.selfEval?.trimmingCharacters(in: .whitespacesAndNewlines), !own.isEmpty {
            VKGlassCard {
                VStack(alignment: .leading, spacing: 10) {
                    VKMezoHead(icon: "pencil", title: "A te értékelésed") { EmptyView() }
                    Text(own).font(.body).foregroundStyle(VK.ink.opacity(0.88)).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        VKGlassCard {
            VStack(alignment: .leading, spacing: 10) {
                VKMezoHead(icon: "sparkles", title: "Boop értékelése") { EmptyView() }
                Group {
                    switch model.aiState {
                    case .pending:
                        HStack(spacing: 10) {
                            ProgressView().tint(VK.ink2)
                            Text("Boop még írja, pár perc…").font(.subheadline).foregroundStyle(VK.ink2)
                        }
                    case .ready(let text):
                        Text(text).font(.body).foregroundStyle(VK.ink.opacity(0.88))
                    case .off:
                        Text("Boop értékelése ki van kapcsolva, ezért ehhez nem írt.").font(.subheadline).foregroundStyle(VK.ink2)
                    case .failed:
                        Text("Boop most nem tudta megírni az értékelést.").font(.subheadline).foregroundStyle(VK.ink2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        Color.clear.frame(height: 20)
    }

    /// Edzés redesign (spec 2026-11-27 §5.4, mezo-r36n9.197.4): the result in one ring, the two numbers beside it, and
    /// Boop's verdict in one line under them (the whole text is in its own card further down).
    private func hero(_ r: WireReport) -> some View {
        MezoPageHero(label: "Az eredmény", hue: hue, glyph: "medal-sun") {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 18) { ring(r); stats(r); Spacer(minLength: 0) }
                VStack(alignment: .leading, spacing: 14) { ring(r); stats(r) }
            }
            .accessibilityElement(children: .combine)
            if let line = verdictLine {
                Text(line).font(.subheadline).foregroundStyle(VK.ink.opacity(0.88))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Boop: \(line)")
            }
        }
    }

    private func ring(_ r: WireReport) -> some View {
        MezoRing(value: r.adherence?.completionPct.map { Double($0) / 100 }, hue: hue, size: 120)
    }

    private func stats(_ r: WireReport) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if let a = r.adherence, let done = a.completedSessions, let planned = a.plannedSessions {
                stat("\(done)/\(planned)", "edzés kész")
            }
            stat("\(r.records?.medalCount ?? 0)", "új rekord")
        }
    }

    /// Boop's one line for the hero; while it is still writing, it says so.
    private var verdictLine: String? {
        switch model.aiState {
        case .ready(let text): mezoVerdictLine(text)
        case .pending: "Boop még írja az értékelését…"
        case .off, .failed: nil
        }
    }

    private func weekBars(_ weeks: [MezoReportWeek]) -> some View {
        let top = Double(max(1, weeks.map { max($0.planned, $0.actual) }.max() ?? 1))
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(weeks) { w in
                    VStack(spacing: 6) {
                        ZStack(alignment: .bottom) {
                            RoundedRectangle(cornerRadius: 7, style: .continuous).fill(VK.track)
                                .frame(height: max(6, CGFloat(Double(w.planned) / top) * 90))
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(LinearGradient(colors: [VK.terheles.opacity(0.95), VK.terheles.opacity(0.55)], startPoint: .top, endPoint: .bottom))
                                .frame(height: CGFloat(Double(w.actual) / top) * 90)
                        }
                        .frame(height: 90, alignment: .bottom)
                        Text("\(w.week)").font(.caption2).monospacedDigit().foregroundStyle(VK.ink3)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(w.week). hét: \(w.actual) sorozat a tervezett \(w.planned)-\(evesBolBol(w.planned))")
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            VKMezoLegend(items: [(VK.terheles, "megcsinált sorozat"), (VK.track, "terv")])
        }
    }

    private func stat(_ v: String, _ l: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(v).font(.system(.title, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink)
            Text(l).font(.footnote).foregroundStyle(VK.ink2)
        }
    }

    private func gain(_ s: WireReport.Strength, top: Double, record: Bool) -> some View {
        let delta = s.deltaKg ?? 0
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(s.exerciseName).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(2)
                if record { MezoTag(text: "rekord", lit: true, hue: hue) }
                Spacer(minLength: 4)
                Text((delta > 0 ? "+" : delta < 0 ? "−" : "") + nkKg(abs(delta)))
                    .font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(delta < 0 ? VK.worse : VK.ink)
            }
            if let line = mezoLiftLine(s) {
                Text(line).font(.caption).foregroundStyle(VK.ink3)
            }
            VKMezoBar(level: top > 0 ? abs(delta) / top : 0).opacity(delta < 0 ? 0.5 : 1)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Boop's verdict in one line: the first sentence of its text, or its first words when that sentence runs long.
func mezoVerdictLine(_ text: String, limit: Int = 140) -> String? {
    let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !t.isEmpty else { return nil }
    var first = t
    if let end = t.firstIndex(where: { ".!?\n".contains($0) }) {
        first = String(t[...end]).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    guard first.count > limit else { return first }
    var cut = String(first.prefix(limit))
    if let space = cut.lastIndex(of: " ") { cut = String(cut[..<space]) }
    return cut.trimmingCharacters(in: CharacterSet(charactersIn: " ,;:")) + "…"
}

/// One week of the report: the working sets planned and done, summed over the muscles.
struct MezoReportWeek: Identifiable, Equatable {
    let week: Int, planned: Int, actual: Int
    var id: Int { week }
}

/// Σ planned vs Σ actual per week from the report's per-muscle arcs; empty when the report carries no volume.
func mezoReportWeeks(_ r: WireReport) -> [MezoReportWeek] {
    var planned: [Int: Int] = [:], actual: [Int: Int] = [:]
    for m in r.volume?.muscles ?? [] {
        for w in m.weeks ?? [] {
            planned[w.week, default: 0] += w.planned ?? 0
            actual[w.week, default: 0] += w.actual ?? 0
        }
    }
    return Set(planned.keys).union(actual.keys).sorted().map { MezoReportWeek(week: $0, planned: planned[$0] ?? 0, actual: actual[$0] ?? 0) }
}

/// „80 → 85 kg × 8" — the first and last top set, when both are known.
func mezoLiftLine(_ s: WireReport.Strength) -> String? {
    guard let a = s.firstTopKg, let b = s.lastTopKg else { return nil }
    let reps = s.lastTopReps.map { " × \($0)" } ?? ""
    return "\(nkKg(a).replacingOccurrences(of: " kg", with: "")) → \(nkKg(b))\(reps)"
}

/// The report's one sentence: „6 hétből 6, 17 edzésből 15 kész. 4 gyakorlatban erősebb lettél."
func mezoReportSentence(_ r: WireReport) -> String {
    var parts: [String] = []
    if let a = r.adherence {
        var line: [String] = []
        if let w = a.plannedWeeks, let d = a.completedWeeks { line.append("\(w) hétből \(d)") }
        if let s = a.plannedSessions, let d = a.completedSessions { line.append("\(s) edzésből \(d) kész") }
        if !line.isEmpty { parts.append(line.joined(separator: ", ") + ".") }
    }
    let up = (r.strength ?? []).filter { ($0.deltaKg ?? 0) > 0 }.count
    if up > 0 { parts.append("\(up) gyakorlatban erősebb lettél.") }
    return parts.joined(separator: " ")
}
