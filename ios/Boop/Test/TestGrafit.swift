import SwiftUI
import BoopCore
import BoopDesign

// Test in the Graphite look (mezo-r36n9.419, reference `ref-test.jpg`): the same `TestState` and closures as the
// shipped tab — only the forms differ. Nothing here reads Health or the server; the page draws what it is handed.

extension TestPage {
    /// The whole tab in the Graphite forms.
    var grContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            TestGrHead(dateLine: dateLine, onCalendar: onCalendar).padding(.top, 6)
            if !week.isEmpty {
                NaploWeekStrip(days: week, onPick: onPickDay, onWeek: onWeek, hue: .regeneracio,
                               markWords: ("Volt mérlegelés.", "Nem volt mérlegelés."))
                    .padding(.top, 4)
            }
            TestGrScenes(state: state, testadatok: testadatok, onSleep: onSleep, onSleepLog: onSleepLog,
                         onWeight: onWeight, onWeightLog: onWeightLog, onTestadatok: onTestadatok, onWizard: onWizard)
                .padding(.top, 16).id("sleep")
            TestGrMonitor(hero: state.hero, profile: testadatok?.profile, onConnect: onConnect)
                .padding(.top, 24).id("summary")
            if showNudge {
                TDNudgeCard(onStart: onNudgeStart, onLater: onNudgeLater).padding(.top, 22)
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
            }
            ForEach(state.groups) { g in TestGrGroup(group: g).padding(.top, 30).id(g.id) }
            TestGrDoor(onOpen: onTestadatok).padding(.top, 32).id("door")
        }
        .padding(.horizontal, GR.margin)
    }
}

// MARK: - Head

/// The brand line, „Test", its one line, and the day (opens the calendar).
private struct TestGrHead: View {
    let dateLine: String
    let onCalendar: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GRBrandLine().padding(.bottom, 10)
            Text("Test").font(.grTitle(34, relativeTo: .largeTitle)).foregroundStyle(GR.ink)
                .accessibilityAddTraits(.isHeader)
            Text("A tested adatai és változásai egy helyen.").font(.subheadline).foregroundStyle(GR.ink2)
                .padding(.top, 2).padding(.trailing, typeSize.isAccessibilitySize ? 0 : 80)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onCalendar) {
                HStack(spacing: 12) {
                    Image(systemName: "calendar").font(.title3).foregroundStyle(GR.ink)
                    Text(dateLine).font(ATType.display(17, .medium, relativeTo: .body)).foregroundStyle(GR.ink)
                        .multilineTextAlignment(.leading).lineLimit(3).minimumScaleFactor(0.6)
                    Image(systemName: "chevron.down").font(.caption.weight(.semibold)).foregroundStyle(GR.ink2)
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(GRPress())
            .padding(.top, 12)
            .accessibilityLabel("Naptár, \(dateLine)")
            .accessibilityHint("Másik nap választása")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .topTrailing) {
            // the living form: contour lines out of the top corner, off the page's edge
            if !typeSize.isAccessibilitySize {
                GRContours(lines: 9, seed: 2.6, amplitude: 18)
                    .frame(width: 260, height: 150)
                    .mask { LinearGradient(colors: [.clear, .black], startPoint: .init(x: 0.1, y: 0.8), endPoint: .init(x: 0.8, y: 0.2)) }
                    .offset(x: 60, y: -36)
            }
        }
    }
}

// MARK: - Shared pieces

/// A card's status line in the Graphite palette: the same words and glyph, the colour by what the glyph means.
private struct TestGrStatus: View {
    let status: TestStatus
    init(_ status: TestStatus) { self.status = status }

    private var color: Color {
        switch status.icon {
        case "checkmark.circle.fill", "arrow.up.circle.fill": GR.forest
        case "exclamationmark.circle.fill": GR.alert
        default: GR.ink2
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: status.icon).font(.footnote.weight(.semibold)).foregroundStyle(color).accessibilityHidden(true)
            Text(status.text).font(.footnote.weight(.medium)).foregroundStyle(status.icon.hasPrefix("exclamation") ? GR.alert : GR.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// „Alvás · tegnap éjjel": the name strong, the window quiet.
private struct TestGrCardTitle: View {
    let text: String
    /// Two short lines (the name, then its window) for the narrow columns of a two-value card.
    var stacked = false
    init(_ text: String, stacked: Bool = false) { self.text = text; self.stacked = stacked }
    var body: some View {
        let parts = text.components(separatedBy: " · ")
        if stacked {
            VStack(alignment: .leading, spacing: 1) {
                Text(parts[0]).font(ATType.display(16.5, .bold, relativeTo: .subheadline)).foregroundStyle(GR.ink)
                    .lineLimit(1).minimumScaleFactor(0.75)
                if parts.count > 1 {
                    Text(parts.dropFirst().joined(separator: " · ")).font(.footnote).foregroundStyle(GR.ink2).lineLimit(1)
                }
            }
        } else {
            flat(parts)
        }
    }

    private func flat(_ parts: [String]) -> some View {
        (Text(parts[0]).font(ATType.display(18, .bold, relativeTo: .headline)).foregroundStyle(GR.ink)
         + Text(parts.count > 1 ? " · " + parts.dropFirst().joined(separator: " · ") : "")
            .font(ATType.display(16, .regular, relativeTo: .subheadline)).foregroundStyle(GR.ink2))
            .fixedSize(horizontal: false, vertical: true)
    }
}

private func testGrNumber(_ v: Double) -> String {
    let a = abs(v)
    let s = a >= 100 ? String(format: "%.0f", v) : String(format: "%.1f", v)
    return s.replacingOccurrences(of: ".", with: ",").replacingOccurrences(of: "-", with: "−")
}

// MARK: - The three scenes: Alvás · Súly · Testadatok

/// The shipped tab's three scenes as porcelain cards with their engravings — the same taps, texts and actions.
private struct TestGrScenes: View {
    let state: TestState
    let testadatok: TestadatokStore?
    let onSleep: () -> Void
    let onSleepLog: () -> Void
    let onWeight: () -> Void
    let onWeightLog: () -> Void
    let onTestadatok: () -> Void
    let onWizard: () -> Void
    @AppStorage(GRBodyChoice.storageKey) private var choiceRaw = GRBodyChoice.auto.rawValue
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VKSceneCarousel(items: TestScene.allCases, widthFraction: 0.94, height: typeSize.isAccessibilitySize ? nil : 446,
                        inset: GR.margin) { s in
            switch s {
            case .sleep: sleep.vkZoomSource(ShellPage.room(RoomEntry(.alvas)), radius: 22)
            case .weight: weight.vkZoomSource(ShellPage.room(RoomEntry(.suly)), radius: 22)
            case .body: bodyCard.vkZoomSource(ShellPage.testadatok(.page), radius: 22)
            }
        }
    }

    private func shell<C: View>(art: String, width: CGFloat, height: CGFloat, seed: Double,
                                @ViewBuilder _ content: () -> C) -> some View {
        content()
            .padding(18)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(alignment: .topTrailing) {
                if !typeSize.isAccessibilitySize {
                    ZStack(alignment: .topTrailing) {
                        GRContours(lines: 6, seed: seed, amplitude: 12).frame(width: 210, height: 130)
                            .mask { LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing) }
                        GRArt(art, alignment: .topTrailing).frame(width: width, height: height)
                            .padding(.top, 12).padding(.trailing, 10)
                    }
                }
            }
            .grCard(radius: 22)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func big(_ t: String, _ unit: String? = nil, size: CGFloat = 46) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(t).font(.grFigure(size)).monospacedDigit().foregroundStyle(GR.ink).lineLimit(1).minimumScaleFactor(0.6)
            if let unit { Text(unit).font(ATType.display(20, .medium, relativeTo: .title3)).foregroundStyle(GR.ink2) }
        }
    }

    private func actions(_ first: String, _ onFirst: @escaping () -> Void, _ second: String, _ onSecond: @escaping () -> Void) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { actionButtons(first, onFirst, second, onSecond) }
            VStack(spacing: 8) { actionButtons(first, onFirst, second, onSecond) }
        }
    }

    @ViewBuilder private func actionButtons(_ first: String, _ onFirst: @escaping () -> Void,
                                            _ second: String, _ onSecond: @escaping () -> Void) -> some View {
        Button(action: onFirst) { GRCapsuleLabel(first, kind: .outline, wide: true) }.buttonStyle(GRPress())
        Button(action: onSecond) { GRCapsuleLabel(second, kind: .go, icon: "plus", wide: true) }.buttonStyle(GRPress())
    }

    // Alvás

    /// The nights in hours on a whole-hour scale, with its labels from the top down.
    static func nightScale(_ nights: [Double?], band: ClosedRange<Double>?) -> (values: [Double?], range: ClosedRange<Double>, band: ClosedRange<Double>?, labels: [String]) {
        let hrs = nights.map { $0.map { $0 / 60 } }
        let b = band.map { ($0.lowerBound / 60)...($0.upperBound / 60) }
        let all = hrs.compactMap { $0 } + (b.map { [$0.lowerBound, $0.upperBound] } ?? [])
        var hi = ((all.max() ?? 9) + 0.2).rounded(.up)
        var lo = max(0, (all.min() ?? 5).rounded(.down) - 1)
        let step: Double = hi - lo > 5 ? 2 : 1
        if step == 2, Int(hi - lo) % 2 != 0 { if lo >= 1 { lo -= 1 } else { hi += 1 } }
        let labels = stride(from: hi, through: lo, by: -step).map { "\(Int($0)) ó" }
        return (hrs, lo...max(hi, lo + 1), b, labels)
    }

    private var sleep: some View {
        let s = state.sleep
        return shell(art: "moon", width: 118, height: 118, seed: 1.3) {
            VStack(alignment: .leading, spacing: 12) {
                Button(action: onSleep) {
                    VStack(alignment: .leading, spacing: 10) {
                        TestGrCardTitle("Alvás · tegnap éjjel")
                        HStack(alignment: .center, spacing: 16) {
                            big(s.lastNight ?? "Nincs éjszaka", size: s.lastNight == nil ? 30 : 46)
                            if let sc = s.score {
                                ZStack {
                                    GRRing(value: Double(sc) / 100, tone: .forest, size: 62, line: 6)
                                    Text("\(sc)").font(.grFigure(22)).foregroundStyle(GR.ink).monospacedDigit()
                                }
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel("\(sc) pont")
                            }
                        }
                        .padding(.trailing, typeSize.isAccessibilitySize ? 0 : 96)
                        if let t = s.times {
                            HStack(spacing: 8) {
                                Image(systemName: "bed.double").font(.subheadline).accessibilityHidden(true)
                                Text(t).font(ATType.display(17, .medium, relativeTo: .body)).monospacedDigit()
                            }
                            .foregroundStyle(GR.ink)
                        }
                        if let st = s.status { TestGrStatus(st) }
                        Spacer(minLength: 0)
                        if !s.nights.compactMap({ $0 }).isEmpty {
                            let scale = Self.nightScale(s.nights, band: s.band)
                            HStack(spacing: 8) {
                                Text("Utolsó \(s.nights.count) éjszaka").font(.footnote).foregroundStyle(GR.ink2)
                                Spacer(minLength: 6)
                                if s.band != nil {
                                    RoundedRectangle(cornerRadius: 2).fill(GR.washGreen).frame(width: 22, height: 9)
                                        .overlay { RoundedRectangle(cornerRadius: 2).strokeBorder(GR.rule, lineWidth: 0.5) }
                                    Text("Szokásos sávod").font(.footnote).foregroundStyle(GR.ink2)
                                }
                            }
                            .accessibilityHidden(true)
                            GRBars(values: scale.values, range: scale.range, band: scale.band, tone: .petrol, yLabels: scale.labels)
                                .frame(height: 104)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(GRPress()).accessibilityElement(children: .combine)
                .accessibilityHint("Megnyitja az éjszaka részleteit")
                actions("Részletek", onSleep, "Rögzítés", onSleepLog)
            }
        }
    }

    // Súly

    private var weight: some View {
        let w = state.weight
        return shell(art: "scale", width: 112, height: 104, seed: 3.4) {
            VStack(alignment: .leading, spacing: 12) {
                Button(action: onWeight) {
                    VStack(alignment: .leading, spacing: 9) {
                        TestGrCardTitle("Súly")
                        if let g = w.goal {
                            Text(g).font(.subheadline.weight(.medium)).foregroundStyle(GR.ink2)
                                .padding(.trailing, typeSize.isAccessibilitySize ? 0 : 110)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        // the trend is the hero; the scale's latest weigh-in sits under it
                        if let kg = w.kg { big(kg, "kg") } else { big("–") }
                        if let p = w.pace {
                            HStack(spacing: 6) {
                                if let up = w.paceUp {
                                    Image(systemName: up ? "arrow.up.right" : "arrow.down.right")
                                        .font(.footnote.weight(.heavy)).accessibilityHidden(true)
                                }
                                Text("Trend · \(p)")
                            }
                            .font(ATType.display(16, .demi, relativeTo: .subheadline)).foregroundStyle(w.paceColor)
                        }
                        if let when = w.latestWhen, let kg = w.latestKg {
                            (Text("\(when): \(kg) kg").font(.subheadline.weight(.semibold)).foregroundStyle(GR.ink)
                             + Text(w.latestDelta.map { " · " + $0 } ?? "").font(.subheadline).foregroundStyle(GR.ink2))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if let t = w.toGoal {
                            HStack(spacing: 8) {
                                Image(systemName: "flag.checkered").font(.subheadline).foregroundStyle(GR.forest).accessibilityHidden(true)
                                Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(GR.ink)
                            }
                        }
                        if let n = w.note { Text(n).font(.footnote).foregroundStyle(GR.ink2) }
                        Spacer(minLength: 0)
                        if w.series.count > 1 {
                            GRLineChart(values: w.series.map { Optional($0) }, tone: .ocean, yLabels: 3, dots: false, format: testGrNumber)
                                .frame(height: 96)
                                .accessibilityHidden(true)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(GRPress()).accessibilityElement(children: .combine)
                .accessibilityHint("Megnyitja a Súly részleteit")
                actions("Részletek", onWeight, "Mérés", onWeightLog)
            }
        }
    }

    // Testadatok és célok

    private var bodyCard: some View {
        let store = testadatok
        let goal = TDGoalSummary(season: store?.season)
        let series = (store?.history?.weeks ?? []).map { Double($0.appliedBaseKcal) }
        let missing = store?.profile.map { tdMissing(profile: $0, hasGoal: store?.hasGoal ?? false, sleep: store?.sleep) } ?? []
        let hasData = store?.profile != nil || store?.energy != nil
        let m = testBodyScene(baseKcal: store?.energy?.baseKcal, targetKcal: store?.energy?.targetKcal,
                              learned: store?.energy?.baseSource == "learned", hasGoal: goal != nil, missing: missing.count,
                              needMin: store?.sleep?.targetMinutes ?? store?.season?.season.sleepNeedMin, ageText: store?.ageText)
        let variant = GRBodyReader.variant(raw: choiceRaw, profile: store?.profile)
        let art = GRAnatomy.composition.asset(variant) ?? "armillary"
        return shell(art: art, width: 122, height: 150, seed: 5.2) {
            VStack(alignment: .leading, spacing: 12) {
                Button(action: onTestadatok) {
                    VStack(alignment: .leading, spacing: 9) {
                        TestGrCardTitle("Testadatok és célok")
                        if hasData {
                            Text("Napi alap").font(.subheadline).foregroundStyle(GR.ink2)
                            big(m.base, "kcal")
                            if let goal {
                                HStack(spacing: 6) {
                                    Image(systemName: goal.trajectory.symbol).font(.footnote.weight(.bold)).accessibilityHidden(true)
                                    Text(goal.pill).font(.subheadline.weight(.semibold))
                                }
                                .foregroundStyle(GR.forest)
                            }
                            if let line = m.sourceLine {
                                Text(line).font(.subheadline).foregroundStyle(GR.ink2).fixedSize(horizontal: false, vertical: true)
                            }
                        } else if store?.loading ?? false {
                            RoundedRectangle(cornerRadius: 8).fill(GR.track).frame(height: 54).accessibilityLabel("Betöltés")
                        } else {
                            Text("Itt adod meg a testadataidat, a célodat és az alvásod időpontját. Ebből számolom a napi keretedet.")
                                .font(.body).foregroundStyle(GR.ink).fixedSize(horizontal: false, vertical: true)
                                .padding(.trailing, typeSize.isAccessibilitySize ? 0 : 110)
                        }
                        Spacer(minLength: 0)
                        if series.count > 1 {
                            GRLineChart(values: series.map { Optional($0) }, tone: .forest, yLabels: 3, dots: false,
                                        format: { String(format: "%.0f", $0) })
                                .frame(height: 90).accessibilityHidden(true)
                        }
                        if hasData, let f = m.footnote {
                            Text(f).font(.footnote).foregroundStyle(GR.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(GRPress()).accessibilityElement(children: .combine)
                .accessibilityHint("Megnyitja a testadatokat és a célokat")
                Button(action: m.wizard ? onWizard : onTestadatok) {
                    GRCapsuleLabel(m.primaryLabel, kind: .go, arrow: "arrow.right", wide: true)
                }
                .buttonStyle(GRPress())
                .accessibilityHint(m.wizard ? "Elindítja a vezetett beállítást" : "Megnyitja a testadatokat és a célokat")
            }
        }
    }
}

// MARK: - Egészségfigyelő

/// The summary without a frame, on a soft wash: how many measured values are in your own usual range, the one
/// sentence, what is off, and the figure — female, male or the neutral study, by the body-figure choice.
private struct TestGrMonitor: View {
    let hero: TestState.Hero
    let profile: TDProfile?
    let onConnect: () -> Void
    @AppStorage(GRBodyChoice.storageKey) private var choiceRaw = GRBodyChoice.auto.rawValue
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let big = typeSize.isAccessibilitySize
        let variant = GRBodyReader.variant(raw: choiceRaw, profile: profile)
        let art = GRAnatomy.monitor.asset(variant) ?? "heart"
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Egészségfigyelő").font(.grTitle(24, relativeTo: .title2)).foregroundStyle(GR.ink)
                    .accessibilityAddTraits(.isHeader)
                if hero.loading {
                    VKSkeleton(hero.sentence) {
                        VStack(alignment: .leading, spacing: 10) { VKBone(120, height: 40); VKBone(210, height: 16); VKBone(160, height: 12) }
                            .vkShimmer()
                    }
                } else {
                    if let d = hero.dial {
                        Text("\(d.normal)/\(d.checked)").font(.grFigure(52)).monospacedDigit()
                            .foregroundStyle(d.normal == d.checked ? GR.forest : GR.ink)
                    }
                    Text(hero.headline).font(ATType.display(18, .demi, relativeTo: .headline)).foregroundStyle(GR.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(hero.sentence).font(.subheadline).foregroundStyle(GR.ink2).lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.trailing, big ? 0 : 150)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Egészségfigyelő. " + hero.headline + ". " + hero.sentence
                                + (hero.dial.map { " \($0.normal) a \($0.checked) értékből normál." } ?? ""))
            if !hero.off.isEmpty {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { chips }
                    VStack(alignment: .leading, spacing: 8) { chips }
                }
                .accessibilityHidden(true)
            }
            if hero.connect {
                Button(action: onConnect) { GRCapsuleLabel("Kapcsold össze", kind: .go) }
                    .buttonStyle(GRPress())
                    .accessibilityHint("Megnyitja az Egészség app összekapcsolását")
            }
            GRBodyChoiceMenu()
        }
        .padding(.top, 22).padding(.bottom, 10)
        .frame(maxWidth: .infinity, minHeight: big ? nil : 236, alignment: .topLeading)
        .background(alignment: .bottomTrailing) {
            ZStack(alignment: .bottomTrailing) {
                // the wash runs off both edges of the page
                UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 110,
                                       style: .continuous)
                    .fill(LinearGradient(colors: [GR.washGreen.opacity(0.75), GR.washGreen.opacity(0.2)], startPoint: .top, endPoint: .bottom))
                    .overlay { GRContours(lines: 6, seed: 7.1, amplitude: 14).padding(.top, 60).opacity(0.7) }
                    .padding(.horizontal, -GR.margin)
                if !big {
                    GRArt(art, alignment: .bottomTrailing).frame(width: 178, height: 226).offset(x: 14)
                }
            }
        }
    }

    @ViewBuilder private var chips: some View {
        ForEach(hero.off, id: \.self) { name in
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.circle.fill").font(.caption).foregroundStyle(GR.alert)
                Text(name).font(.footnote.weight(.semibold)).foregroundStyle(GR.ink)
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(Capsule().fill(GR.porcelain).overlay(Capsule().strokeBorder(GR.alert.opacity(0.5), lineWidth: 1)))
        }
    }
}

// MARK: - The measurement groups

/// One group of body values: body composition one value to a card with its long chart, the others two to a card —
/// each against your own usual band, with the family's engraving in the corner.
private struct TestGrGroup: View {
    let group: TestState.Group
    @Environment(\.dynamicTypeSize) private var typeSize

    private struct CardItem: Identifiable {
        let id: String
        let metrics: [TestState.Metric]
    }

    private var cards: [CardItem] {
        let per = group.id == "comp" || typeSize.isAccessibilitySize ? 1 : 2
        return stride(from: 0, to: group.metrics.count, by: per).map { i in
            let part = Array(group.metrics[i..<min(i + per, group.metrics.count)])
            return CardItem(id: part.map(\.id).joined(separator: "+"), metrics: part)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GRSectionHead(group.title, rule: false, size: 22)
            if group.metrics.contains(where: \.measured) {
                VKSceneCarousel(items: cards, widthFraction: 0.94, height: typeSize.isAccessibilitySize ? nil : 286, inset: GR.margin) { c in
                    card(c)
                }
            } else {
                Text(group.empty).font(.subheadline).foregroundStyle(GR.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// The engraving for a card, by what its first value measures.
    private func art(_ m: TestState.Metric) -> String {
        switch m.icon {
        case "drop.fill": "scale"
        case "figure.strengthtraining.traditional": "muscle"
        case "heart.fill", "waveform.path.ecg": "heart"
        default: "lungs"
        }
    }

    private func tone(_ m: TestState.Metric) -> GRTone {
        switch m.icon {
        case "heart.fill", "lungs.fill", "thermometer.medium": .ocean
        default: .forest
        }
    }

    private func card(_ c: CardItem) -> some View {
        let single = c.metrics.count == 1
        return Group {
            if single, let m = c.metrics.first {
                column(m, labels: 4, chart: 118, trailing: typeSize.isAccessibilitySize ? 0 : 118, stacked: false)
            } else {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(Array(c.metrics.enumerated()), id: \.element.id) { i, m in
                        if i > 0 { Rectangle().fill(GR.rule).frame(width: 1).padding(.vertical, 4) }
                        column(m, labels: 3, chart: 92, trailing: i == c.metrics.count - 1 ? 60 : 0, stacked: true)
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(alignment: .topTrailing) {
            if !typeSize.isAccessibilitySize, let first = c.metrics.first {
                ZStack(alignment: .topTrailing) {
                    GRContours(lines: 5, seed: Double(first.title.count), amplitude: 10).frame(width: 170, height: 96)
                        .mask { LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing) }
                    GRArt(art(first), alignment: .topTrailing)
                        .frame(width: single ? 138 : 70, height: single ? 112 : 74)
                        .padding(.top, 8).padding(.trailing, 6)
                        .opacity(single ? 1 : 0.92)
                }
            }
        }
        .grCard(radius: 22)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    /// One value: its name and window, the figure, its status, and the chart against the usual band.
    private func column(_ m: TestState.Metric, labels: Int, chart: CGFloat, trailing: CGFloat, stacked: Bool) -> some View {
        let enough = m.series.compactMap { $0 }.count > 1
        return VStack(alignment: .leading, spacing: 6) {
            // the name and the figure keep clear of the engraving in the corner; the status runs the full width
            VStack(alignment: .leading, spacing: 6) {
                TestGrCardTitle(m.title, stacked: stacked)
                if let v = m.value {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: 5) { figure(v); unit(m.unit) }
                        VStack(alignment: .leading, spacing: 0) { figure(v); unit(m.unit) }
                    }
                } else {
                    Text("Nincs mai adat").font(ATType.display(20, .demi, relativeTo: .title3)).foregroundStyle(GR.ink2)
                }
            }
            .padding(.trailing, trailing)
            if let s = m.status { TestGrStatus(s).padding(.trailing, stacked ? 0 : trailing) }
            Spacer(minLength: 4)
            if enough {
                GRLineChart(values: m.series, band: m.band, tone: tone(m), yLabels: labels, dots: m.series.count <= 40, format: testGrNumber)
                    .frame(height: chart)
            } else {
                Text("Kevés a mérés a görbéhez.").font(.footnote).foregroundStyle(GR.ink2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(m.accessibility)
    }

    private func figure(_ v: String) -> some View {
        Text(v).font(.grFigure(38)).monospacedDigit().foregroundStyle(GR.ink).lineLimit(1).minimumScaleFactor(0.7)
    }

    private func unit(_ u: String) -> some View {
        Text(u).font(ATType.display(17, .medium, relativeTo: .body)).foregroundStyle(GR.ink2).lineLimit(1).minimumScaleFactor(0.6)
    }
}

// MARK: - The closing door

/// „Testadatok és célok" once more at the foot of the page, as the reference closes: a soft tile and one button.
private struct TestGrDoor: View {
    let onOpen: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 14) { words; Spacer(minLength: 4); button }
            VStack(alignment: .leading, spacing: 12) { words; button }
        }
        .padding(.horizontal, 20).padding(.vertical, 22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .grTile(.forest, seed: 9.4)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Testadatok és célok").font(.grTitle(21, relativeTo: .title3)).foregroundStyle(GR.ink)
                .accessibilityAddTraits(.isHeader)
            Text("A testadataid, a célod és az alvásod időpontja egy helyen.").font(.subheadline).foregroundStyle(GR.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var button: some View {
        Button(action: onOpen) { GRCapsuleLabel("Megnyitom", kind: .go) }
            .buttonStyle(GRPress())
            .accessibilityHint("Megnyitja a testadatokat és a célokat")
    }
}
