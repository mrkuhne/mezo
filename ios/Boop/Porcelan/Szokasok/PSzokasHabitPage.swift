import SwiftUI
import BoopCore
import BoopDesign

/// **One habit's page in Porcelán** (row 29, `mezo-r36n9.421.25`): the same estimate, eight weeks and signals as
/// `SzokasHabitPage`. The lead is how far it runs by itself (a dial in the chain's colour, the stage word, the four
/// stages drawn, the sentence); the recipe is read-only rows in one well (no arrow in the sentence, `IZLES.md`); the
/// eight weeks and „Ami segít neki" follow. The round pencil in the head opens the wizard to edit it.
struct PSzokasHabitPage: View {
    let store: HabitStore
    let habit: SzHabitView
    let hue: SzHue
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var formation: SzFormation?
    @State private var loaded = false
    @State private var wizard: SzWizardLaunch?

    private var h: PCHue { PSz.hue(hue) }

    var body: some View {
        PSzBackPage(title: habit.title, scene: hue == .evening ? "este" : "szokas", onClose: { dismiss() }) {
            if let c = chain, let current = c.habits.first(where: { $0.key == habit.key }) {
                PCRoundButton("pencil", label: "Szerkesztem", size: 40) {
                    wizard = SzWizardLaunch(draft: .editing(current, chainKey: c.key, chain: c))
                }
            }
        } content: {
            lead
            recipe
            if let f = formation, !f.days.isEmpty { weeks(f.days) }
            if !signals.isEmpty { helps }
        }
        .task {
            formation = await store.formation(habit.key)
            #if DEBUG
            if formation == nil, PSzokasokPreview.on { formation = PSzokasokPreview.formation() }
            #endif
            loaded = true
        }
        .fullScreenCover(item: $wizard) { l in SzokasVarazslo(store: store, draft: l.draft) { wizard = nil } }
    }

    // MARK: Lead: how far it runs by itself

    private var chain: SzChainView? { store.chains.first { $0.habits.contains { $0.key == habit.key } } }

    private var stage: Int? {
        guard let f = formation, let a = f.automaticityPct else { return nil }
        if a >= f.thresholdPct { return 3 }
        if a >= 60 { return 2 }
        if a >= 25 { return 1 }
        return 0
    }

    private var estimateSentence: String {
        "\(waitNumberWord(formation?.minReps ?? 5)) ismétlés után megbecsülöm, mikor válik szokássá."
    }

    /// While the estimate has too few repetitions: what there is of what it needs (mezo-r36n9.526).
    private var estimateWait: WaitProgress? {
        guard loaded, let f = formation, f.automaticityPct == nil || f.reps < f.minReps, f.minReps > 0 else { return nil }
        return .collecting(have: f.reps, need: f.minReps, .repetition)
    }

    private var estimateLine: String {
        guard loaded else { return "Számolom…" }
        guard let f = formation else { return "Most nem értem el a becslést." }
        if f.automaticityPct == nil || f.reps < f.minReps {
            return "\(min(f.reps, f.minReps)) megvan \(PCWaitWords.article(f.minReps)) \(f.minReps) ismétlés közül. \(estimateSentence)"
        }
        if stage == 3 { return "Beérett: magától megy. Láncolj rá újat." }
        if let lo = f.weeksLo, let hi = f.weeksHi {
            let l = max(1, Int(lo.rounded())), hh = max(l, Int(hi.rounded()))
            let range = l == hh ? "\(l)" : "\(l)–\(hh)"
            return "Még nagyjából \(range) hét, amíg magától megy. Egy kihagyás nem nulláz, csak lassít."
        }
        return "Egy kihagyás nem nulláz, csak lassít."
    }

    private var lead: some View {
        let a = formation?.automaticityPct
        let word = stage.map { SzokasHabitPage.stages[$0] } ?? (loaded ? "még nincs becslés" : "")
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
                                                  : AnyLayout(HStackLayout(alignment: .center, spacing: 18))
        return PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: PSz.lead, lead: PSz.lead != nil) {
            layout {
                PCDial(value: a.map(Double.init), hue: h, size: 116, valueText: a.map { "\($0)" }, unit: a == nil ? nil : "%",
                       accessibilityName: "Magától megy")
                VStack(alignment: .leading, spacing: 8) {
                    Text(word.prefix(1).uppercased() + word.dropFirst())
                        .font(PCFont.display(22, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    stages
                    if let wait = estimateWait {
                        PCWaitLine(wait, sentence: estimateSentence, hue: h)
                    } else {
                        Text(estimateLine).font(PCFont.body).foregroundStyle(PC.ink2).lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a.map { "Magától megy: \($0) százalék" } ?? "Még nincs becslés")
        .accessibilityValue([stage.map { "\(SzokasHabitPage.stages[$0]), a négy szakasz közül a \($0 + 1)." }, estimateLine]
            .compactMap { $0 }.joined(separator: " "))
    }

    /// The four stages as four short bars, lit up to where it is now.
    private var stages: some View {
        HStack(spacing: 4) {
            ForEach(0..<SzokasHabitPage.stages.count, id: \.self) { i in
                Capsule().fill(stage.map { i <= $0 } == true ? h.strong : PC.ink3.opacity(0.22)).frame(width: 22, height: 6)
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: The recipe

    private var anchorText: String? {
        if let a = habit.anchorCopy, !a.isEmpty { return a }
        if let k = habit.anchorKey, let t = chain?.habits.first(where: { $0.key == k })?.title { return "miután: \(t.lowercased())" }
        return nil
    }

    private var chainLine: String {
        guard let c = chain, let i = c.habits.firstIndex(where: { $0.key == habit.key }) else { return "Szokás" }
        return "\(c.title), \(i + 1). szem"
    }

    private var recipe: some View {
        var rows: [(symbol: String, text: String, spoken: String)] = [(PSz.symbol(hue), chainLine, chainLine)]
        if let a = anchorText {
            let t = a.prefix(1).uppercased() + a.dropFirst()
            rows.append(("bell.fill", t, "Horgony: \(t)"))
        }
        if let cheer = habit.celebration, !cheer.isEmpty { rows.append(("star.fill", "Ünneplésül: \(cheer)", "Ünneplésül: \(cheer)")) }
        return PCWell(padding: 0, radius: PC.tileRadius) {
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { k, r in
                    if k > 0 { PCRule(inset: 66) }
                    HStack(spacing: 12) {
                        PCGlyphSeat(r.symbol, hue: h, size: 38)
                        Text(r.text).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(r.spoken)
                }
            }
            .padding(.vertical, 4)
        }
    }

    // MARK: The last eight weeks

    private func weeks(_ days: [SzStreakDay]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            PCGroupHead("Az elmúlt 8 hét")
            PCWell(padding: 16, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 14) {
                    grid(days)
                    HStack(spacing: 14) {
                        legend(.done, "megvolt"); legend(.missed, "kimaradt"); legend(nil, "nem volt napja")
                    }
                    .accessibilityHidden(true)
                }
            }
        }
    }

    /// The last 56 days as 8 week columns, Monday at the top (the old page's grid).
    private func grid(_ days: [SzStreakDay]) -> some View {
        let byDate = Dictionary(days.map { ($0.date, $0.state) }, uniquingKeysWith: { a, _ in a })
        var cal = Calendar(identifier: .gregorian); cal.firstWeekday = 2; cal.timeZone = .current
        let today = cal.startOfDay(for: Date())
        let weekStart = cal.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        let first = cal.date(byAdding: .day, value: -49, to: weekStart) ?? today
        let names = ["H", "K", "Sz", "Cs", "P", "Sz", "V"]
        return VStack(spacing: 5) {
            ForEach(0..<7, id: \.self) { d in
                HStack(spacing: 5) {
                    Text(names[d]).font(.system(.caption2, design: .rounded).weight(.medium)).foregroundStyle(PC.ink3)
                        .frame(width: 20, alignment: .leading)
                    ForEach(0..<8, id: \.self) { w in
                        let date = cal.date(byAdding: .day, value: w * 7 + d, to: first) ?? today
                        let state = byDate[HabitStore.dayString(date)]
                        cell(state).frame(height: 18)
                    }
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Az elmúlt 8 hétből \(days.filter { $0.state == .done }.count) nap megvolt, \(days.filter { $0.state == .missed }.count) kimaradt")
    }

    /// A day of the grid: done filled in the chain's colour; missed an empty cell with a red rim, so it never reads as
    /// a paler „done" next to the rose morning chain; no day of its own a quiet empty cell.
    private func cell(_ state: SzWeekState?) -> some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        return shape.fill(state == .done ? h.strong : PC.ink3.opacity(0.14))
            .overlay { if state == .missed { shape.strokeBorder(PC.worse, lineWidth: 2) } }
    }

    private func legend(_ state: SzWeekState?, _ t: String) -> some View {
        HStack(spacing: 5) {
            cell(state).frame(width: 14, height: 14)
            Text(t).font(PCFont.footnote).foregroundStyle(PC.ink2)
        }
    }

    // MARK: What helps it

    private var signals: [(String, Int)] {
        guard let f = formation else { return [] }
        var out: [(String, Int)] = []
        if let t = f.timeConstancyPct { out.append(("Azonos napszak", t)) }
        if let a = f.anchorConstancyPct { out.append((anchorText.map { "Horgony: \($0)" } ?? "Horgony", a)) }
        if let c = f.consistencyPct { out.append(("Rendszeresség", c)) }
        return out
    }

    private var helps: some View {
        VStack(alignment: .leading, spacing: 14) {
            PCGroupHead("Ami segít neki")
            PCWell(padding: 0, radius: PC.tileRadius) {
                VStack(spacing: 0) {
                    ForEach(Array(signals.enumerated()), id: \.offset) { k, s in
                        if k > 0 { PCRule(inset: 18) }
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(s.0).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 8)
                                Text("\(s.1)%").font(PCFont.number(15, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink2)
                            }
                            PCBar(fraction: Double(s.1) / 100, hue: h, height: 6)
                        }
                        .padding(.horizontal, 18).padding(.vertical, 12)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(s.0): \(s.1) százalék")
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }
}
