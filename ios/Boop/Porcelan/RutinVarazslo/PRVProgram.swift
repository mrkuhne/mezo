import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Edzésprogram: the muscles' weight and the programme that fits (the real new-block model in the wizard)

/// The three tiers in the area's hues: Hangsúly the training rose, Építés the Rutin teal, Tartás quiet.
func prvTierHue(_ tier: MuscleTier) -> PCHue {
    switch tier {
    case .emphasize: .load
    case .grow: .recovery
    case .maintain: .neutral
    }
}

/// 7 · „Mire figyeljünk?": the week's set budget in front, then every muscle with its three-way switch.
struct PRVHangsuly: View {
    @Environment(RTWizardFlow.self) private var flow
    @State private var blocked: UjBlokkBlocked?
    @State private var meanings = false

    var body: some View {
        PRVStep(step: .hangsuly, title: "Mire figyeljünk?", why: "Izmonként mondd meg: hangsúly, építés vagy tartás.") {
            if let model = flow.intake {
                budget(model)
                muscles(model)
                Button { meanings = true } label: {
                    HStack(spacing: 8) {
                        PCSymbol("questionmark.circle", size: 18)
                        Text("Mit jelentenek?").font(.system(.subheadline, design: .rounded).weight(.semibold))
                    }
                    .foregroundStyle(PC.actionText).frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .task { if model.phase == .editing { await model.refresh() } }
            }
        }
        .sheet(isPresented: $meanings) { PRVTierSheet { meanings = false }.pcSheetStyle() }
    }

    @ViewBuilder private func budget(_ model: NewBlockModel) -> some View {
        let evaluation: WireEvaluation? = { if case .candidates(let c) = model.phase { c.lead?.evaluation } else { nil } }()
        let emphasized = model.tiers.values.filter { $0 == "emphasize" }.count
        if let data = PlanBudget(intake: model.intakeBudget, evaluation: evaluation, tier: { MuscleTier(wire: model.tier($0)) },
                                 minutes: model.minutes, days: model.days.count, emphasized: emphasized) {
            PRVBudget(data: data, counts: UjBlokkAlapok.muscles.reduce(into: [MuscleTier: Int]()) { $0[MuscleTier(wire: model.tier($1)), default: 0] += 1 })
        }
    }

    private func muscles(_ model: NewBlockModel) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(UjBlokkAlapok.muscles.enumerated()), id: \.element) { i, m in
                if i > 0 { PCRule(inset: 0) }
                VStack(alignment: .leading, spacing: 8) {
                    PRVTierRow(name: SubMuscles.groupName(m), tier: MuscleTier(wire: model.tier(m)),
                               disabled: { model.check(m, to: $0.rawValue) != .ok }) { tier in
                        let result = model.setTier(m, tier.rawValue)
                        blocked = planRaiseText(result, emphasizeMax: model.intakeBudget?.emphasizeMax ?? 2).map { UjBlokkBlocked(muscle: m, text: $0) }
                    }
                    if let b = blocked, b.muscle == m {
                        Text(b.text).font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.worseText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 10)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 4)
        .background { PCRaised() }
    }
}

/// The week's budget, the step's one coloured part: used / capacity sets with the tier split as one bar, the tier
/// counts as its legend, and a line only when it is over or full.
struct PRVBudget: View {
    let data: PlanBudget
    let counts: [MuscleTier: Int]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        PCWell(padding: 16, tint: .load, lead: true) {
            VStack(alignment: .leading, spacing: 12) {
                (Text("\(data.used) / \(data.capacity)").font(PCFont.number(30, .semibold, relativeTo: .title)).foregroundStyle(data.over ? PC.worseText : PC.ink)
                 + Text("  sorozat egy héten").font(PCFont.body).foregroundStyle(PC.ink2))
                    .contentTransition(.numericText())
                bar
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 14) { legend }
                    VStack(alignment: .leading, spacing: 6) { legend }
                }
                if data.over || data.full {
                    Text(data.over ? "Túllépi a keretet: vegyél le egy izmot Tartásra, vagy adj hozzá időt."
                                   : "A keret tele: feljebb csak úgy tehetsz egy izmot, ha egy másikat lejjebb veszel.")
                        .font(PCFont.footnote).foregroundStyle(data.over ? PC.worseText : PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .animation(reduceMotion ? nil : .snappy, value: data.used)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Heti keret: \(data.used) a \(data.capacity) sorozatból \(data.week). Hangsúly \(data.emphasizeCount) a \(data.emphasizeMax)-ből, Építés \(counts[.grow] ?? 0), Tartás \(counts[.maintain] ?? 0).")
    }

    @ViewBuilder private var legend: some View {
        ForEach([MuscleTier.emphasize, .grow, .maintain], id: \.self) { t in
            HStack(spacing: 6) {
                Circle().fill(prvTierHue(t).strong).frame(width: 9, height: 9)
                Text(t == .emphasize ? "\(t.hungarian) \(data.emphasizeCount) / \(data.emphasizeMax)" : "\(t.hungarian) \(counts[t] ?? 0)")
                    .font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.ink2).lineLimit(1)
            }
        }
    }

    private var bar: some View {
        GeometryReader { g in
            let total = CGFloat(max(1, max(data.capacity, data.emphasize + data.grow + data.maintain, data.used)))
            HStack(spacing: 2) {
                ForEach([(data.emphasize, MuscleTier.emphasize), (data.grow, .grow), (data.maintain, .maintain)], id: \.1) { v, t in
                    if v > 0 { Capsule().fill(prvTierHue(t).strong).frame(width: max(4, g.size.width * CGFloat(v) / total)) }
                }
                Spacer(minLength: 0)
            }
            .background { PCPressed(radius: 6) }
            .clipShape(Capsule())
        }
        .frame(height: 12)
    }
}

/// One muscle and its three-way switch; the switch wraps under the name when the text is large.
struct PRVTierRow: View {
    let name: String
    let tier: MuscleTier
    var disabled: (MuscleTier) -> Bool = { _ in false }
    let set: (MuscleTier) -> Void
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                label.frame(minWidth: 92, alignment: .leading)
                PRVTierSwitch(name: name, tier: tier, disabled: disabled, set: set).frame(maxWidth: 250)
            }
            VStack(alignment: .leading, spacing: 8) { label; PRVTierSwitch(name: name, tier: tier, disabled: disabled, set: set) }
        }
    }
    private var label: some View {
        Text(name).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.85)
    }
}

/// Tartás · Építés · Hangsúly drawn as one sunken track; the chosen one is a raised key in its tier's colour; a raise
/// the budget does not allow is dimmed (a tap still answers, with the reason under the row).
struct PRVTierSwitch: View {
    /// The muscle, said with each key so a swipe across rows keeps which muscle a key belongs to.
    let name: String
    let tier: MuscleTier
    var disabled: (MuscleTier) -> Bool = { _ in false }
    let set: (MuscleTier) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var key

    var body: some View {
        HStack(spacing: 2) {
            ForEach([MuscleTier.maintain, .grow, .emphasize], id: \.self) { item in
                let on = item == tier
                let off = !on && disabled(item)
                Button { withAnimation(reduceMotion ? nil : .snappy) { set(item) } } label: {
                    Text(item.hungarian).font(.system(.footnote, design: .rounded).weight(.semibold))
                        .foregroundStyle(on ? prvTierHue(item).text : (off ? PC.ink3.opacity(0.55) : PC.ink2))
                        .lineLimit(1).minimumScaleFactor(0.75)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background { if on { PCRaised(radius: 20).matchedGeometryEffect(id: "key", in: key) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(PCPress())
                .accessibilityLabel("\(name): \(item.hungarian)")
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                .accessibilityHint(off ? "Most nem fér bele a heti keretbe" : "")
            }
        }
        .padding(3)
        .background { PCPressed(radius: 23) }
        .frame(minHeight: 46)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }
}

/// „Mit jelentenek?": the three tiers in one sheet (behind the door; the step itself stays the switches).
struct PRVTierSheet: View {
    let close: () -> Void
    private let rows: [(MuscleTier, String)] = [
        (.emphasize, "Itt építünk a legtöbbet."),
        (.grow, "Rendesen nő."),
        (.maintain, "Megtartja, amit eddig felépítettél."),
    ]
    var body: some View {
        PCSheetPage("Mit jelentenek?", onClose: close) {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(rows, id: \.0) { t, line in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Circle().fill(prvTierHue(t).strong).frame(width: 10, height: 10)
                        (Text(t.hungarian).font(PCFont.bodyStrong).foregroundStyle(PC.ink) + Text("  " + line).font(PCFont.body).foregroundStyle(PC.ink2))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Text("A heti keret szab határt annak, mennyi fér bele.").font(PCFont.footnote).foregroundStyle(PC.ink3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } foot: {
            PCStepFoot("Értem", action: close)
        }
    }
}

/// 8 · „Melyik program legyen?": the programmes that fit, the recommended one picked; the template is made on „Tovább".
struct PRVProgram: View {
    @Environment(RTWizardFlow.self) private var flow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: WireCandidates?
    @State private var chosen = 0

    var body: some View {
        @Bindable var flow = flow
        PRVStep(step: .program, title: "Melyik program legyen?", why: "Ami belefér a napjaidba és az idődbe.") {
            if let model = flow.intake {
                Group {
                    if let c = shown {
                        VStack(spacing: 12) {
                            ForEach(Array(c.candidates.enumerated()), id: \.element.splitKey) { i, candidate in
                                PRVCandidate(candidate: candidate, limit: model.minutes, selected: chosen == i) {
                                    withAnimation(reduceMotion ? nil : .snappy) { chosen = i }
                                    flow.picked = candidate
                                }
                            }
                        }
                        Text("A percek pihenővel együtt értendők. A gyakorlatokat a következő lépésben látod, ott bármit átírhatsz.")
                            .font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                    } else if case .failed = model.phase {
                        PRVNotice(text: "Nem értem el a szervert, ezért most nem tudok programot ajánlani.") { Task { await model.refresh() } }
                    } else {
                        PRVNotice(text: "Keresem a jó programokat", loading: true)
                    }
                }
                .onChange(of: model.phase, initial: true) { _, phase in
                    guard case .candidates(let c) = phase else { return }
                    if shown?.candidates.map(\.splitKey) != c.candidates.map(\.splitKey) {
                        // back from a later step: the one he picked, not the recommended one again
                        chosen = c.candidates.firstIndex { $0.splitKey == flow.picked?.splitKey } ?? c.candidates.firstIndex { $0.recommended } ?? 0
                    }
                    shown = c
                    flow.picked = c.candidates.indices.contains(chosen) ? c.candidates[chosen] : nil
                    #if DEBUG
                    if UserDefaults.standard.integer(forKey: "rutinLap") > 0, flow.page == .program, flow.model.draft.blockTemplateId == nil { flow.makeTemplate() }
                    #endif
                }
                .task { if model.phase == .editing { await model.refresh() } }
            }
        } foot: {
            PRVFoot(step: .program, busy: flow.working, hold: flow.picked == nil ? "Előbb válassz egy programot." : nil)
        }
    }
}

/// A quiet sunken line inside a step: loading, or a failure with „Újra".
struct PRVNotice: View {
    let text: String
    var loading = false
    var retry: (() -> Void)?
    var body: some View {
        HStack(spacing: 10) {
            if loading { ProgressView() }
            Text(text).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if let retry {
                Button("Újra", action: retry).buttonStyle(PCPlain()).font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(PC.actionText).frame(minHeight: 44)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 96, alignment: .leading)
        .background { PCPressed(radius: PC.wellRadius) }
        .accessibilityElement(children: .combine)
    }
}

/// One programme to pick: its name, which days it trains, the longest day's minutes, the week's days as bars against
/// the minute limit, and the server's reasons. The picked one is raised with a teal ring and a filled mark.
struct PRVCandidate: View {
    let candidate: WireCandidate
    let limit: Int
    let selected: Bool
    let select: () -> Void
    private var over: Bool { candidate.longest > limit }

    var body: some View {
        Button(action: select) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        if candidate.recommended { PCStatusPill("Ajánlott", hue: .recovery) }
                        else if over { PCStatusPill("Túllépi a \(limit) percet", hue: .load) }
                        Text(candidate.splitLabel).font(PCFont.display(21, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        if let line = candidate.dayLine {
                            Text(line).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 6)
                    mark
                }
                (Text("~\(candidate.longest) perc").font(PCFont.number(19, .semibold, relativeTo: .headline)).foregroundStyle(over ? PC.worseText : PC.ink)
                 + Text("  a leghosszabb nap").font(PCFont.footnote).foregroundStyle(PC.ink2))
                PRVDayBars(minutes: UjBlokkDayBars.minutes(candidate.evaluation), limit: limit)
                // „fits_time" says what the minute line and the bars already show: not written twice.
                let lines = candidate.reasons.filter { $0.code != "fits_time" }.compactMap { planReasonLine($0, target: limit) }
                if !lines.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(Array(lines.enumerated()), id: \.offset) { _, l in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                PCSymbol(l.tone == .warn ? "exclamationmark.triangle.fill" : "checkmark", size: 13)
                                    .foregroundStyle(l.tone == .warn ? PC.worseText : PRVChapter.edzes.hue.text)
                                Text(l.text).font(PCFont.footnote).foregroundStyle(l.tone == .warn ? PC.worseText : PC.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { PCRaised(tint: selected ? .recovery : nil) }
            .overlay {
                RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous)
                    .strokeBorder(PC.action.opacity(selected ? 0.9 : 0), lineWidth: 2)
            }
            .contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    private var mark: some View {
        ZStack {
            if selected {
                Circle().fill(PC.action)
                PCSymbol("checkmark", size: 12, weight: .bold).foregroundStyle(PC.onAction)
            } else {
                PCPressed(radius: 13)
            }
        }
        .frame(width: 26, height: 26)
        .accessibilityHidden(true)
    }
}

/// The week as seven columns: the minutes of each training day against the limit (a dashed line); a rest day empty.
struct PRVDayBars: View {
    let minutes: [Int?]
    let limit: Int
    private var top: CGFloat { CGFloat(max(limit, minutes.compactMap { $0 }.max() ?? 0)) * 1.1 }
    private let height: CGFloat = 44

    var body: some View {
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(Array(minutes.enumerated()), id: \.offset) { i, m in
                VStack(spacing: 5) {
                    ZStack(alignment: .bottom) {
                        PCPressed(radius: 5).frame(height: height)
                        if let m {
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(m > limit ? PCHue.load.strong : PRVChapter.edzes.hue.strong.opacity(0.75))
                                .frame(height: max(6, height * CGFloat(m) / top))
                        }
                    }
                    .frame(height: height)
                    Text(planWeekdayShort[i]).font(.system(.caption2, design: .rounded).weight(.semibold))
                        .foregroundStyle(m == nil ? PC.ink3 : PC.ink2).lineLimit(1).fixedSize()
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(m.map { "\(planWeekdayShort[i]): kb. \($0) perc" } ?? "\(planWeekdayShort[i]): pihenőnap")
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(PC.ink2).frame(height: 1)
                .mask(HStack(spacing: 3) { ForEach(0..<40, id: \.self) { _ in Rectangle().frame(width: 4) } })
                .padding(.bottom, 17 + height * CGFloat(limit) / top)
                .accessibilityHidden(true)
        }
    }
}
