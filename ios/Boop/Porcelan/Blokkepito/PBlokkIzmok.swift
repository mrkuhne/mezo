import SwiftUI
import BoopCore
import BoopDesign

// Izmok (rebuild row 21): what the week looks like in one card, what Atlas would change, then every
// muscle as a tile. The tile opens the muscle's own sheet: level, band, days, a missing movement, weeks and the why.

struct PBlokkIzmok: View {
    let model: BlockBuilderModel
    let ui: DayEditUI
    let budget: PlanBudget?
    /// No character on a wizard step.
    var figure = true
    let open: (String) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The muscles he has to look at first, then the rest in the body's order.
    private var muscles: [WireMuscleEvaluation] {
        let all = model.bandedMuscles
        return all.filter { $0.fit != "inside" } + all.filter { $0.fit == "inside" }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            lead
            proposals
            let columns = Array(repeating: GridItem(.flexible(), spacing: PC.gap), count: typeSize.isAccessibilitySize ? 1 : 2)
            LazyVGrid(columns: columns, spacing: PC.gap) {
                ForEach(muscles, id: \.muscle) { m in
                    PBlokkMuscleTile(m: m, tier: model.draft?.tier(m.muscle) ?? .grow,
                                     missing: model.coverageFinding(m.muscle) != nil) { open(m.muscle) }
                }
            }
        }
    }

    // MARK: the lead card

    /// Only when the minutes are really missing (not while the first answer is on its way), and he can set them here.
    private var asksForMinutes: Bool { model.minutesTarget == nil && figure }

    private var lead: some View {
        PCSceneCard(hue: PBlokk.hue, scene: "tervez", object: "pc-obj-kettlebell", fallback: "list.clipboard.fill", height: figure ? 150 : 0, share: 0.36, figureShown: figure,
                    footShown: budget != nil || asksForMinutes) {
            VStack(alignment: .leading, spacing: 8) {
                Text(PBlokkText.headline(outside: model.outside.count)).font(PCFont.display(24, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if model.evaluationStale { Text("Frissítem a számokat…").font(PCFont.footnote).foregroundStyle(PC.ink2) }
            }
            .animation(reduceMotion ? nil : .smooth, value: model.outside.count)
        } foot: {
            if let budget { PBlokkBudget(data: budget, path: model.shownPath, baseWeek: PBlokkText.baseWeek(model.shownPath, letter: model.shownWeek, current: model.currentWeek), flatWeek: model.shownWeek.map { "\($0.the)\u{00A0}héten" } ?? "egy héten") } else {
                Text("Állítsd be a Mezociklus résznél, meddig tarthat egy edzés, és megmutatom, mennyi fér bele egy hétbe.")
                    .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: what Atlas would change

    /// Every set the one button would change, before he presses it (today's „Igazítsd a sávba").
    @ViewBuilder private var proposals: some View {
        let changes = model.outside.flatMap { PBlokkText.changes(model, muscle: $0.muscle) }
        if !changes.isEmpty, model.indicesFresh {
            PCTile {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        PCGlyphSeat("target", hue: PBlokk.hue, size: 36)
                        Text("Így kerülne a helyére").font(PCFont.tile).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                    }
                    PBlokkChanges(changes: changes)
                    PBlokkWordButton("Igazítsd a sávba", filled: true) {
                        withAnimation(reduceMotion ? nil : .snappy) { model.applyAllProposals() }
                    }
                    .disabled(!model.canApplyProposals).opacity(model.canApplyProposals ? 1 : 0.5)
                }
            }
            .transition(.opacity)
        }
    }
}

/// The week's sets against what fits in the training days: one bar, one colour, its end says what fits. The levels are
/// on the tiles, the Hangsúly limit in the muscle's sheet.
struct PBlokkBudget: View {
    let data: PlanBudget
    let path: [WirePathWeek]
    let baseWeek: String
    /// When every week carries the same: „egy héten", or the shown one of an A–B block („a B héten").
    var flatWeek = "egy héten"
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            (Text("\(base)").font(PCFont.number(26, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
             + Text("  sorozat \(grows ? baseWeek : flatWeek)").font(PCFont.body).foregroundStyle(PC.ink))
                .contentTransition(.numericText()).fixedSize(horizontal: false, vertical: true)
            bar
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { peak; Spacer(minLength: 0); fits }
                VStack(alignment: .leading, spacing: 4) { peak; fits }
            }
            .font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.ink2)
            // „a legnehezebb" does not fit the smallest phone at the very largest size.
            .dynamicTypeSize(...DynamicTypeSize.accessibility4)
            if data.over || data.full {
                Text(data.over ? "Ennyi nem fér bele \(data.days) nap \(data.minutes) percébe: vegyél le egy izmot Tartásra, vagy adj hozzá időt."
                               : "A keret tele: feljebb csak úgy tehetsz egy izmot, ha egy másikat lejjebb veszel.")
                    .font(PCFont.footnote).foregroundStyle(data.over ? PC.worseText : PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .animation(reduceMotion ? nil : .snappy, value: data.used)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(base) sorozat \(grows ? baseWeek + ", \(data.week) \(data.used)" : flatWeek), \(data.capacity) fér bele.\(data.over ? " Túlléped a keretet." : data.full ? " A keret tele." : "")")
    }

    /// The week the muscle cards show; the bar and the limit speak for the heaviest one.
    private var base: Int { path.first?.total ?? data.used }
    private var grows: Bool { base != data.used }
    @ViewBuilder private var peak: some View {
        if grows { Text("\(data.week) \(data.used)").foregroundStyle(data.over ? PC.worseText : PC.ink2).fixedSize(horizontal: false, vertical: true) }
    }
    private var fits: some View { Text("\(data.capacity) fér bele") }

    private var bar: some View {
        GeometryReader { g in
            let share = min(1, CGFloat(data.used) / CGFloat(max(1, data.capacity)))
            Capsule().fill(data.over ? PC.worse : PBlokk.hue.strong).frame(width: max(8, (g.size.width - 4) * share)).padding(2)
        }
        .frame(height: 12)
        .background { PCPressed(radius: 6) }
    }
}

/// One muscle: its place on the body, the week's sets on its band, and its level. Tapping opens everything else.
struct PBlokkMuscleTile: View {
    let m: WireMuscleEvaluation
    let tier: MuscleTier
    let missing: Bool
    let open: () -> Void

    var body: some View {
        let inside = m.fit == "inside"
        Button(action: open) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .top, spacing: 6) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(SubMuscles.groupName(m.muscle)).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                            .lineLimit(2).minimumScaleFactor(0.8).fixedSize(horizontal: false, vertical: true)
                        Text(tier.hungarian).font(PCFont.footnote.weight(tier == .emphasize ? .semibold : .regular))
                            .foregroundStyle(tier == .emphasize ? PBlokk.hue.text : PC.ink2).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    PBlokkBody(muscle: m.muscle, size: 50)
                }
                PBlokkBand(value: m.weeklySets, low: m.band.low, high: m.band.high, inside: inside)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(m.weeklySets)").font(PCFont.number(22, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                        .contentTransition(.numericText())
                    Text(inside ? "sorozat" : PBlokkText.verdict(fit: m.fit, diff: m.diff)).font(PCFont.footnote)
                        .foregroundStyle(inside ? PC.ink2 : PC.worseText).lineLimit(1).minimumScaleFactor(0.8)
                }
                if missing {
                    Text("Hiányzik egy mozgás").font(PCFont.footnote).foregroundStyle(PBlokk.hue.text).lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background { PCRaised(radius: PC.tileRadius) }
            .contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(SubMuscles.groupName(m.muscle)), \(tier.hungarian): heti \(m.weeklySets) sorozat, \(PBlokkText.verdict(fit: m.fit, diff: m.diff)). A sávja \(m.band.low)–\(m.band.high).\(missing ? " Hiányzik egy kiegészítő mozgás." : "")")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Megnyitja az izmot")
    }
}

/// A movement the muscle lacks, with the one exercise Atlas would add; once taken, the line that can take it back.
struct PBlokkCoverage: View {
    let model: BlockBuilderModel
    let ui: DayEditUI
    let muscle: String
    @State private var why = UserDefaults.standard.string(forKey: "previewBlokkHiany") == "why"
    @State private var adding: PBlokkAdding?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if let f = model.coverageFinding(muscle) { finding(f) }
            else if let day = model.coverageAddedDay(muscle), let name = model.draft?.days[safe: day]?.name { added(day, name) }
        }
        .sheet(item: $adding) { a in PBlokkAddSheet(model: model, ui: ui, day: a.day, muscles: a.muscles).edzesSheetStyle([.large]) }
    }

    private func finding(_ f: WireCoverageFinding) -> some View {
        let day = f.proposal.flatMap { model.draftDay(weekday: $0.dayIndex) }
        let dayName = day.flatMap { model.draft?.days[safe: $0]?.name }
        return PCTile {
            VStack(alignment: .leading, spacing: 14) {
                Text(f.verdictText.replacingOccurrences(of: " — ", with: ": ")).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let p = f.proposal, let dayName {
                    let rx = p.prescription ?? .fallback
                    HStack(spacing: 12) {
                        thumb(p)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(p.exercise.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                            Text("\(dayName) · \(rx.workingSets) × \(rx.repMin == rx.repMax ? "\(rx.repMin)" : "\(rx.repMin)–\(rx.repMax)")")
                                .font(PCFont.footnote).foregroundStyle(PC.ink2)
                        }
                        Spacer(minLength: 0)
                    }
                    .accessibilityElement(children: .combine)
                    if !p.reasonText.isEmpty { Text(p.reasonText).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true) }
                } else {
                    Text("Ehhez most nem találtam olyan gyakorlatot, ami a termedben megvan. A teljes listából választhatsz.")
                        .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { actions(f, day: day, dayName: dayName) }
                    VStack(alignment: .leading, spacing: 10) { actions(f, day: day, dayName: dayName) }
                }
                if !f.whyText.isEmpty {
                    Button { withAnimation(reduceMotion ? nil : .snappy) { why.toggle() } } label: {
                        HStack(spacing: 5) {
                            Text("Miért?").font(.system(.subheadline, design: .rounded).weight(.semibold))
                            Image(systemName: "chevron.down").font(.caption2.weight(.bold)).rotationEffect(.degrees(why ? 180 : 0))
                        }
                        .foregroundStyle(PC.actionText).frame(minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(PCPress())
                    .accessibilityValue(why ? "nyitva" : "csukva")
                    if why { Text(f.whyText).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true) }
                }
            }
        }
        .transition(.opacity)
    }

    @ViewBuilder private func actions(_ f: WireCoverageFinding, day: Int?, dayName: String?) -> some View {
        if let day, let dayName {
            PBlokkWordButton("Hozzáadom", filled: true) {
                withAnimation(reduceMotion ? nil : .snappy) { _ = model.acceptCoverage(muscle) }
                ui.structuralEdit(day: day)
            }
            .accessibilityLabel("Hozzáadom: \(f.proposal?.exercise.name ?? ""), \(coverageSublative(dayName))")
        }
        PBlokkWordButton("Mást választok") {
            if let d = model.coverageOtherDay(muscle) { adding = PBlokkAdding(day: d, muscles: Set(f.muscles)) }
        }
        .accessibilityLabel("Mást választok: \(SubMuscles.groupName(f.group).lowercased())")
    }

    @ViewBuilder private func thumb(_ p: WireCoverageProposal) -> some View {
        if let url = BoopConfig.mediaURL(p.exercise.imageStartUrl) {
            NKRemoteThumb(url, size: 54, corner: 15).accessibilityHidden(true)
        } else { PBlokkBody(muscle: p.exercise.muscle ?? muscle, size: 54).background { PCPressed(radius: 15) } }
    }

    private func added(_ day: Int, _ name: String) -> some View {
        PCWell {
            HStack(spacing: 10) {
                Image(systemName: "checkmark").font(.footnote.weight(.bold)).foregroundStyle(PC.better).accessibilityHidden(true)
                Text("Hozzáadva \(coverageAllative(name))").font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Button {
                    withAnimation(reduceMotion ? nil : .snappy) { model.undoCoverage(muscle) }
                    ui.structuralEdit(day: day)
                } label: {
                    Text("Visszavonom").font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(PC.actionText)
                        .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
            }
        }
        .transition(.opacity)
    }
}

struct PBlokkAdding: Identifiable { let day: Int; let muscles: Set<String>; var id: Int { day } }

// MARK: - One muscle

/// Everything about one muscle: its level, the week against its band, what Atlas would change, a missing movement, the
/// weeks ahead, and why the band is what it is.
struct PBlokkMuscleSheet: View {
    let model: BlockBuilderModel
    let ui: DayEditUI
    let muscle: String
    let onClose: () -> Void
    @State private var blocked: String?
    @State private var why = false
    /// The edit sheets opened over this one (the page's own `ui.sheet` belongs to the page under it).
    @State private var sheet: DayEditSheet?
    @State private var picking: TechniquePick?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let draft = model.draft {
            // nil once its last exercise is gone: the evaluation drops the muscle, the sheet stays for the undo and the add.
            let m = model.muscle(muscle)
            let tier = draft.tier(muscle)
            PCSheetPage(SubMuscles.groupName(muscle), scene: TrainScene.workout([.init(muscle: muscle, sets: 1)], name: nil), onClose: onClose) {
                VStack(alignment: .leading, spacing: 10) {
                    PRVTierSwitch(name: SubMuscles.groupName(muscle), tier: tier,
                                  disabled: { RaiseCheck.rank($0.rawValue) > RaiseCheck.rank(tier.rawValue) && model.canRaise(muscle) != .ok }) {
                        blocked = planRaiseText(model.setTier(muscle, $0), emphasizeMax: model.evaluation?.budget?.emphasizeMax ?? 2)
                    }
                    if let blocked { PBlokkWarning(blocked) } else if let b = model.evaluation?.budget {
                        Text("Hangsúlyon most \(b.emphasizeCount) izom van, legfeljebb \(b.emphasizeMax) lehet.")
                            .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                if let m { week(m, draft) }
                PBlokkMuscleRows(model: model, ui: ui, muscle: muscle, sheet: $sheet) { picking = $0 }
                if let m { proposal(m) }
                PBlokkCoverage(model: model, ui: ui, muscle: muscle)
                ForEach(Array((m?.consecutiveHeavy ?? []).enumerated()), id: \.offset) { _, c in
                    if let text = heavy(c, draft) { PCWell { PBlokkWarning(text) } }
                }
                if let m {
                    weeks
                    reason(m, tier: tier)
                }
            }
            .disabled(model.saveState == .saving)
            .modifier(PBlokkEditSheets(model: model, ui: ui, sheet: $sheet, picking: $picking))
        }
    }

    private func week(_ m: WireMuscleEvaluation, _ draft: BlockDraft) -> some View {
        let inside = m.fit == "inside"
        return PCWell(padding: 18, radius: PC.tileRadius, tint: PBlokk.hue, lead: true) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(m.weeklySets)").font(PCFont.number(44, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                        .contentTransition(.numericText())
                    Text("sorozat \(PBlokkText.baseWeek(model.shownPath, letter: model.shownWeek, current: model.currentWeek))").font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                VStack(alignment: .leading, spacing: 8) {
                    PBlokkBand(value: m.weeklySets, low: m.band.low, high: m.band.high, inside: inside, height: 14)
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline) { band(m); Spacer(minLength: 8); verdict(m) }
                        VStack(alignment: .leading, spacing: 2) { band(m); verdict(m) }
                    }
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    if m.band.sportAdjusted {
                        Text("A sport is terheli, ezért a sávja lejjebb van.").font(PCFont.footnote).foregroundStyle(PC.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                PBlokkWeekRow(sets: PBlokkText.byWeekday(m, days: draft.days))
            }
        }
    }

    private func band(_ m: WireMuscleEvaluation) -> some View {
        Text("Sáv \(m.band.low)–\(m.band.high)").foregroundStyle(PC.ink2).lineLimit(1)
    }
    private func verdict(_ m: WireMuscleEvaluation) -> some View {
        Text(vkSentence(PBlokkText.verdict(fit: m.fit, diff: m.diff))).lineLimit(1)
            .foregroundStyle(m.fit == "inside" ? PCHue.recovery.text : PC.worseText)
    }

    @ViewBuilder private func proposal(_ m: WireMuscleEvaluation) -> some View {
        if m.fit != "inside", model.indicesFresh {
            let changes = PBlokkText.changes(model, muscle: muscle)
            PCTile {
                VStack(alignment: .leading, spacing: 14) {
                    if changes.isEmpty {
                        Text(model.proposalOnlyOnLockedDay(muscle) ? PBlokkText.proposalLocked : PBlokkText.proposalNeedsNew)
                            .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    } else {
                        HStack(spacing: 10) {
                            PCGlyphSeat("target", hue: PBlokk.hue, size: 36)
                            Text("Így kerülne a helyére").font(PCFont.tile).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                        }
                        PBlokkChanges(changes: changes)
                        Text(PBlokkText.proposalRule).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                        PBlokkWordButton("Elfogadom", filled: true) { withAnimation(reduceMotion ? nil : .snappy) { model.applyProposal(muscle) } }
                            .disabled(!model.canApplyProposals).opacity(model.canApplyProposals ? 1 : 0.5)
                    }
                }
            }
            .transition(.opacity)
        }
    }

    /// A–B weeks: whose turn the week is; the light week is nobody's.
    private func letter(_ w: WirePathWeek) -> BlockWeek? { model.shownWeek == nil || w.phase == "Deload" ? nil : .of(w.week) }

    /// The muscle's sets week by week through the whole block.
    @ViewBuilder private var weeks: some View {
        let path = model.evaluation?.path ?? []
        if path.count > 1 {
            VStack(alignment: .leading, spacing: 12) {
                PCGroupHead("Hétről hétre")
                PCColumns(path.map { w in
                    let v = w.muscles[muscle] ?? 0
                    return .init(w.week, name: letter(w).map { "\(w.week). \($0.rawValue)" } ?? "\(w.week).", value: Double(v), text: "\(v)")
                }, height: 74, summary: "Hétről hétre: " + path.map { w in "\(w.week). hét, \(letter(w).map { $0.title + ", " } ?? "")\(w.muscles[muscle] ?? 0) sorozat" }.joined(separator: ", "))
            }
        }
    }

    private func reason(_ m: WireMuscleEvaluation, tier: MuscleTier) -> some View {
        let source = m.basis?.source
        let known = ["landmarks_rp", "maintain_third", "sport_adjusted"].contains(source ?? "")
        return PCTile {
            VStack(alignment: .leading, spacing: 12) {
                Button { withAnimation(reduceMotion ? nil : .snappy) { why.toggle() } } label: {
                    HStack(spacing: 10) {
                        PCGlyphSeat("book.pages.fill", hue: PBlokk.hue, size: 36)
                        Text("Miért ennyi?").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.down").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).rotationEffect(.degrees(why ? 180 : 0))
                    }
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityValue(why ? "nyitva" : "csukva")
                if why {
                    para(PBlokkText.bandReason(tier: tier, low: m.band.low, high: m.band.high, sport: m.band.sportAdjusted))
                    para("A sáv az a heti kemény sorozatszám, amitől ez az izom még nő, és amit még jól kipihensz. \(m.band.low) alatt lassabban fejlődik, \(m.band.high) fölött már inkább csak fáraszt.")
                    if known {
                        para("Kutatások szerint edzett embereknél izmonként heti 12–20 kemény sorozat jó tartomány: több sorozat több növekedést hoz, egy határig. A te sávod ebből a becslésből jön; Hangsúly szinten a felső részéhez közelítünk.")
                        para("Ahol egy izom csak Tartást kap, ott a növelő adag nagyjából harmada is megtartja a méretét. Ezért egyik izom sem megy le nullára.")
                        Text("Forrás: összefoglaló kutatások a heti sorozatszám és az izomnövekedés kapcsolatáról (2017, 2022), és a megtartó edzésről (2011).")
                            .font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private func para(_ t: String) -> some View {
        Text(t).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
    }

    /// „A hát két egymást követő napon kap nehéz adagot: hétfőn 7, kedden 4 kemény sorozatot."
    private func heavy(_ c: WireConsecutive, _ draft: BlockDraft) -> String? {
        guard let a = draft.days[safe: c.dayIndex]?.weekdayIndex, let b = draft.days[safe: c.nextDayIndex]?.weekdayIndex else { return nil }
        let name = SubMuscles.groupName(muscle).lowercased()
        let article = "aáeéiíoóöőuúüű".contains(name.first ?? "x") ? "Az" : "A"
        return "\(article) \(name) két egymást követő napon kap nehéz adagot: \(planWeekdayOn(a)) \(c.sets), \(planWeekdayOn(b)) \(c.nextSets) kemény sorozatot. Ha az egyik napról egy gyakorlatot máshová teszel, rendben lesz."
    }
}

/// The muscle's exercises under the days they stand on, with the same cards as on Napok: he changes the sets here and
/// sees the band above move, without having to remember which day to look for.
struct PBlokkMuscleRows: View {
    let model: BlockBuilderModel
    let ui: DayEditUI
    let muscle: String
    @Binding var sheet: DayEditSheet?
    let pick: (TechniquePick) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let draft = model.draft {
            let trained = shown(draft)
            VStack(alignment: .leading, spacing: 14) {
                PCGroupHead("Gyakorlatok")
                if trained.isEmpty {
                    Text("Még nincs rá gyakorlat ezen a héten.").font(PCFont.body).foregroundStyle(PC.ink2)
                }
                ForEach(trained, id: \.day) { t in day(draft, t.day, t.rows) }
                if let d = ui.deleted, d.row.muscle == muscle, ui.canUndo(model.draft) { PBlokkUndo(model: model, ui: ui) }
                add(draft)
            }
            #if DEBUG
            .task {
                // -previewBlokkMuscle settings|add|undo with -previewBlokkWhy <muscle>: the edits that open from here.
                guard let first = trained.first, let row = first.rows.first.map({ draft.days[first.day].exercises[$0] }) else { return }
                switch UserDefaults.standard.string(forKey: "previewBlokkMuscle") {
                case "settings": sheet = .settings(row.id)
                case "add": sheet = .add(first.day, muscles: [muscle])
                case "undo": ui.remove(row.id, from: model)
                default: break
                }
            }
            #endif
        }
    }

    /// The days of the week on screen; a workout that stands on several of them comes once, with all its days.
    private func places(_ draft: BlockDraft) -> [Int] {
        var seen: Set<String> = []
        return model.shownDays.filter { i in draft.days[i].workoutKey.map { seen.insert($0).inserted } ?? true }
    }
    private func shown(_ draft: BlockDraft) -> [(day: Int, rows: [Int])] {
        let keep = Set(places(draft))
        return PBlokkText.trained(draft.days, muscle: muscle).filter { keep.contains($0.day) }
    }
    private func weekdays(_ draft: BlockDraft, _ index: Int) -> String {
        guard let key = draft.days[index].workoutKey else { return draft.days[index].name }
        return PBlokkText.weekdays(model.shownDays.filter { draft.days[$0].workoutKey == key }, draft.days).capitalizedFirst
    }

    private func day(_ draft: BlockDraft, _ index: Int, _ rows: [Int]) -> some View {
        let d = draft.days[index]
        let capped = model.indicesFresh ? Set((model.day(index)?.exerciseCapWarnings ?? []).map(\.exerciseIndex)) : []
        let warned = EditorRules.warnings(d)
        return VStack(alignment: .leading, spacing: 8) {
            (Text(weekdays(draft, index)).foregroundStyle(PBlokk.hue.text) + Text("  \(d.title)").foregroundStyle(PC.ink2))
                .font(PCFont.label).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            ForEach(rows.map { (index: $0, row: d.exercises[$0]) }, id: \.row.id) { r in
                PBlokkExerciseCard(exercise: r.row, techniques: draft.techniquesEnabled, capped: capped.contains(r.index),
                                   warnings: warned.filter { $0.exerciseId == r.row.id }, locked: model.isLocked(index),
                                   lifted: false, reorder: false,
                                   settings: { sheet = .settings(r.row.id) },
                                   swap: { sheet = .swap(r.row.id) },
                                   remove: { withAnimation(reduceMotion ? nil : .snappy) { ui.remove(r.row.id, from: model) } },
                                   technique: { pick(TechniquePick(day: index, exercise: r.index)) },
                                   move: { _ in }, drag: DragGesture()) // haptic: none, the drag does nothing here
            }
        }
    }

    /// He picks the day, then the finder opens on this muscle. The running day is not offered (the server refuses it).
    private func add(_ draft: BlockDraft) -> some View {
        Menu {
            ForEach(places(draft), id: \.self) { i in
                let d = draft.days[i]
                if !model.isLocked(i) {
                    PCSystemButton(d.exercises.isEmpty ? "\(d.name), pihenőnap" : "\(weekdays(draft, i)), \(d.title)") { sheet = .add(i, muscles: [muscle]) }
                }
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "plus").font(.headline.weight(.semibold)).foregroundStyle(PC.actionText).frame(width: 44, height: 44)
                    .background { PCRaised(radius: 22) }
                Text("Gyakorlat hozzáadása").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                Spacer(minLength: 0)
            }
            .padding(12)
            .background { PCPressed(radius: 34) }
            .contentShape(Capsule())
        }
        .pcOpenTap()
        .accessibilityHint("Válaszd ki a napot")
    }
}
