import SwiftUI
import BoopCore
import BoopDesign

/// **The Alvás page in Atlas · Porcelán** (row 24b, `mezo-r36n9.421.16`). Today's `AlvasRoom` in the canon: the same
/// brief, the same context (the bedtime reminder, the pulse drill), the same tabs (Ma · Hét · Előzmények) and
/// tonight's short path; no new logic. Header: back · wordmark · „i" (the sleep score's explainer, the score page's
/// sheet). The hero is the sleep score's dial beside the waking scene. The night card opens the night's details
/// (`onLink(.sleep)` → the shared `SleepSheet` door → `PAlvasNightSheet`). Opened by `AlvasRoom` when the switch is on,
/// so every entry of the room lands here. Not the sleep *score* page (`PScoreDetailPage`, row 8).
struct PAlvasPage: View {
    let brief: Brief
    let ctx: MaiContext
    let onLink: (Brief.Link) -> Void
    let onBack: () -> Void

    @Environment(\.openDestination) private var openDestination
    @State private var selected = "Ma"
    @State private var info = false

    /// Alvás's own violet, which is also the Test page's: the page and its card wear the same hue.
    static let hue = PCHue.sleep

    var body: some View {
        let c = maiCopy(brief, .alvas)
        PCPage(tab: .test, lean: .cool) {
            HStack(spacing: 8) {
                PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onBack)
                Spacer(minLength: 8)
                PCWordmark(compact: true)
                Spacer(minLength: 8)
                PCRoundButton("info", label: "Mit jelent ez a pontszám?", size: 40) { info = true }
            }
            .frame(height: 48)
        } content: {
            hero(c)
            PCInnerTabs(["Ma", "Hét", "Előzmények"], selected: $selected, hue: Self.hue)
            switch selected {
            case "Hét": het
            case "Előzmények": elozmenyek
            default: ma(c)
            }
            tonight
        }
        .sheet(isPresented: $info) { PScoreInfoSheet(kind: .alvas).pcSheetStyle() }
        .toolbar(.hidden, for: .navigationBar)
        #if DEBUG
        .onAppear { if let t = UserDefaults.standard.string(forKey: "previewRoomTab") { selected = t } }
        #endif
    }

    private func ask() { openDestination(.chat) }

    // MARK: - Hero: the score beside the waking scene

    private func hero(_ c: MaiCopy) -> some View {
        VStack(spacing: 12) {
            PCBeside("ebredes", height: 196, maxWidth: 150) {
                ZStack(alignment: .bottom) {
                    Ellipse().fill(PC.shade(0.10)).frame(width: 210, height: 26).blur(radius: 8).offset(y: 14)
                        .accessibilityHidden(true)
                    PCDial(value: c.score.map(Double.init), hue: Self.hue, size: 200, valueText: c.score.map { "\($0)" } ?? "–",
                           accessibilityName: "Alvás pontszám")
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(c.score.map { "Alvás pontszám: \($0) a százból" } ?? "Alvás pontszám: nincs mai adat")
            Text(c.headline).font(PCFont.group).foregroundStyle(PC.ink).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    // MARK: - Ma

    @ViewBuilder private func ma(_ c: MaiCopy) -> some View {
        nightCard
        if !c.sentence.isEmpty { PCAtlasNote(text: c.sentence) }
        if let s = brief.day.sleep, roomShowsHypnogram(s) { stages(s) }
        if !HiddenAreas.isHidden(.pulzus) {
            Button { ctx.drill(.pulzus) } label: {
                PCTray { PCShelfRow(symbol: "heart.fill", hue: .load, title: "Pulzus", line: "Nyugalmi és napi pulzus", opens: true) }
            }
            .buttonStyle(PCPress())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Pulzus: nyugalmi és napi pulzus")
            .accessibilityAddTraits(.isButton)
        }
        PSulyAsk(title: "Kérdezd Atlast az alvásodról", ask: ask)
    }

    /// The lead card, raised because it opens the night's details: the night's length, its deep part with the week's
    /// direction, the resting pulse, the clock times.
    private var nightCard: some View {
        let s = brief.day.sleep
        let deepTrend = Self.deepTrend(s?.deepMin, week: brief.day.deepSleepWeek)
        let hr = brief.day.restingHrWeek.last ?? nil
        let spoken = ["Az éjszaka", s.map { "\(hoursMinutes($0.totalMin)) alvás" } ?? "nincs alvásadat",
                      s?.deepMin.map { "\($0) perc mély alvás" + (deepTrend > 0 ? ", több a heti átlagnál" : deepTrend < 0 ? ", kevesebb a heti átlagnál" : "") },
                      hr.map { "nyugalmi pulzus \($0)" }, s?.bedtime.map { "\($0)-kor aludtál el" }, s?.wakeup.map { "\($0)-kor ébredtél" }]
            .compactMap { $0 }.joined(separator: ", ")
        return Button { onLink(.sleep) } label: {
            PCTile(tint: Self.hue, lead: true) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        PCSymbol("moon.zzz.fill").font(.title3).foregroundStyle(Self.hue.text).accessibilityHidden(true)
                        Text(s.map { hoursMinutes($0.totalMin) } ?? "–").font(PCFont.number(40, .semibold, relativeTo: .largeTitle))
                            .foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right").font(.headline.weight(.bold)).foregroundStyle(PC.ink3)
                            .accessibilityHidden(true)
                    }
                    HStack(alignment: .top, spacing: 8) {
                        value("moon.fill", s?.deepMin.map { "\($0)" }, unit: "p", label: "mély alvás", trend: deepTrend)
                        value("heart.fill", hr.map { "\($0)" }, unit: "bpm", label: "nyugalmi pulzus", trend: 0)
                        value("bed.double.fill", s?.bedtime, unit: "", label: s?.wakeup.map { "ébredés \($0)" } ?? "elalvás", trend: 0)
                    }
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Megnyitja: \(DrillText.sleepDetail)")
    }

    private func value(_ symbol: String, _ v: String?, unit: String, label: String, trend: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                PCSymbol(symbol).font(.footnote).foregroundStyle(Self.hue.text)
                Text(v ?? "–").font(PCFont.number(20, .semibold, relativeTo: .title3))
                    .foregroundStyle(v == nil ? PC.ink3 : PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                if v != nil, !unit.isEmpty { Text(unit).font(PCFont.footnote).foregroundStyle(PC.ink3) }
                if trend != 0 {
                    PCSymbol(trend > 0 ? "arrow.up.right" : "arrow.down.right").font(.caption.weight(.bold))
                        .foregroundStyle(trend > 0 ? PC.better : PC.worse)
                }
            }
            Text(label).font(PCFont.label).foregroundStyle(PC.ink2).lineLimit(2).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func stages(_ s: Brief.Sleep) -> some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead("Az éjszaka menete")
            PCWell(padding: 16, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 8) {
                    PCHypnogram(segments: s.hypnogram.map { (stage: $0.stage, minutes: Double($0.minutes)) })
                        .frame(height: 110)
                    HStack { Text(s.bedtime ?? "–"); Spacer(); Text(s.wakeup ?? "–") }
                        .font(PCFont.footnote.weight(.medium)).monospacedDigit().foregroundStyle(PC.ink3)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Alvásszakaszok \(s.bedtime ?? "")-tól \(s.wakeup ?? "")-ig. A lejjebb lévő szakaszok a mély alvás.")
        }
    }

    // MARK: - Hét

    @ViewBuilder private var het: some View {
        let values = brief.day.deepSleepWeek
        VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead("Mélyalvás", line: "7 nap")
            if let w = weekSeries(values) {
                PCWell(padding: 16, radius: PC.tileRadius) {
                    VStack(alignment: .leading, spacing: 14) {
                        PCWeekBars(values: w.values, labels: weekLabels(endingOn: brief.date, count: w.values.count),
                                   hue: Self.hue, average: w.average)
                            .frame(height: 150)
                        weekNumbers(values)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Self.weekSpoken(values))
            } else {
                PSulyQuiet(text: DrillText.noWeek)
            }
        }
        if !brief.day.observations.isEmpty {
            VStack(alignment: .leading, spacing: PC.gap) {
                PCGroupHead("Ami hatott rá")
                PCTray {
                    VStack(spacing: 0) {
                        ForEach(Array(brief.day.observations.enumerated()), id: \.offset) { k, o in
                            if k > 0 { PCRule() }
                            // one sentence with its key words in bold: the old card's bold title repeated them
                            let p = observationParts(o)
                            HStack(alignment: .top, spacing: 12) {
                                PCGlyphSeat("sparkles", hue: Self.hue, size: 38)
                                (Text(p.lead) + Text(o.bold).fontWeight(.semibold).foregroundColor(PC.ink) + Text(p.tail))
                                    .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(.horizontal, 16).padding(.vertical, 12)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        }
        PSulyAsk(title: "Kérdezd Atlast, mitől alszol jobban", ask: ask)
    }

    /// The three numbers a week is read by: the average, the best day and today against them.
    @ViewBuilder private func weekNumbers(_ values: [Int?]) -> some View {
        if let n = Self.weekNumbers(values) {
            HStack(alignment: .top, spacing: 8) {
                PCStat("heti átlag", value: "\(n.average)", unit: "p", size: 22).frame(maxWidth: .infinity, alignment: .leading)
                PCStat("a hét legjobbja", value: "\(n.best)", unit: "p", size: 22).frame(maxWidth: .infinity, alignment: .leading)
                HStack(alignment: .lastTextBaseline, spacing: 4) {
                    PCStat("ma", value: n.today.map { "\($0)" } ?? "–", unit: "p", hue: Self.hue, size: 22)
                    if let t = n.today, t != n.average {
                        PCSymbol(t > n.average ? "arrow.up.right" : "arrow.down.right").font(.caption.weight(.bold))
                            .foregroundStyle(t > n.average ? PC.better : PC.worse)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: - Előzmények

    @ViewBuilder private var elozmenyek: some View {
        let rows = Array(drillDays(.alvas, brief).reversed())       // today on top
        VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead("A napok mögötte", line: rows.isEmpty ? nil : "mély alvás")
            if rows.isEmpty {
                PSulyQuiet(text: "Néhány nap adat után itt sorakoznak a napjaid, a legfrissebb elöl.")
            } else {
                PCTray {
                    VStack(spacing: 0) {
                        ForEach(Array(rows.enumerated()), id: \.element.day) { i, r in
                            if i > 0 { PCRule() }
                            HStack(spacing: 12) {
                                Text(r.day).font(r.today ? PCFont.bodyStrong : PCFont.body).foregroundStyle(PC.ink)
                                    .frame(minWidth: 64, alignment: .leading)
                                PCBar(fraction: r.fill, hue: Self.hue, height: 8)
                                Text(r.value).font(PCFont.number(17, .semibold, relativeTo: .body)).foregroundStyle(PC.ink)
                                    .frame(minWidth: 56, alignment: .trailing)
                            }
                            .padding(.horizontal, 18).frame(minHeight: 52)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(r.day)\(r.today ? ", ma" : ""): \(r.value) mély alvás")
                        }
                    }
                }
            }
        }
        PSulyAsk(title: "Kérdezd Atlast a hosszú távú alvásodról", ask: ask)
    }

    // MARK: - Ma este (the area's short path)

    @ViewBuilder private var tonight: some View {
        let steps = withReminder(PathBuilder.steps(for: .alvas, brief: brief, now: ctx.now, evening: ctx.evening),
                                 time: ctx.reminder.isOn ? ctx.reminder.time : nil)
        VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead("Mit tehetsz")
            PCTray {
                VStack(spacing: 0) {
                    ForEach(Array(steps.enumerated()), id: \.element.id) { k, st in
                        if k > 0 { PCRule() }
                        PCShelfRow(symbol: vkSymbol(st.glyph), hue: st.done ? Self.hue : .neutral, title: st.title,
                                   line: st.sub.isEmpty ? nil : st.sub) {
                            Text(st.time).font(PCFont.number(15, .semibold, relativeTo: .subheadline)).monospacedDigit()
                                .foregroundStyle(st.done ? PC.ink3 : PC.ink)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityValue(st.done ? "megtörtént" : "tervezett")
                        stepExtra(st)
                    }
                    if !steps.isEmpty { PCRule() }
                    // the area's bedtime reminder (the old icon grid's „Lefekvés" and the step's „Emlékeztess")
                    PCSwitchRow("Lefekvés emlékeztető",
                                line: ctx.reminder.isOn ? (ctx.reminder.time.map { reminderPillTitle($0) } ?? "Bekapcsolva") : "Kikapcsolva",
                                symbol: ctx.reminder.isOn ? "bell.fill" : "bell.slash.fill",
                                isOn: Binding(get: { ctx.reminder.isOn }, set: { if $0 != ctx.reminder.isOn { ctx.toggleReminder() } }))
                        .padding(.horizontal, 18).padding(.vertical, 6)
                }
            }
        }
    }

    @ViewBuilder private func stepExtra(_ st: PathStep) -> some View {
        switch st.id {
        case "sleep-night":
            if let s = brief.day.sleep, !roomShowsHypnogram(s) {
                Text("Az alvásszakaszaidat erről az éjszakáról nem látom.").font(PCFont.footnote).foregroundStyle(PC.ink2)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 66).padding(.trailing, 18).padding(.bottom, 12)
            }
        case "bedtime", "wind-down":
            if !brief.tonightTip.isEmpty {
                Text(brief.tonightTip).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 66).padding(.trailing, 18).padding(.bottom, 12)
            }
        default:
            EmptyView()
        }
    }

    // MARK: - Pure words and numbers (tested in `PAlvasTextTests`)

    static func deepTrend(_ deep: Int?, week: [Int?]) -> Int {
        guard let deep, let delta = deepDelta(deep: deep, week: week) else { return 0 }
        return delta == 0 ? 0 : (delta > 0 ? 1 : -1)
    }

    static func weekNumbers(_ values: [Int?]) -> (average: Int, best: Int, today: Int?)? {
        let known = values.compactMap { $0 }
        guard !known.isEmpty else { return nil }
        let average = Int((Double(known.reduce(0, +)) / Double(known.count)).rounded())
        return (average, known.max() ?? 0, values.last ?? nil)
    }

    static func weekSpoken(_ values: [Int?]) -> String {
        guard let n = weekNumbers(values) else { return "Mélyalvás, 7 nap: nincs adat" }
        let today = n.today.map { "ma \($0) perc" + ($0 == n.average ? ", mint az átlag" : $0 > n.average ? ", az átlag fölött" : ", az átlag alatt") }
            ?? "ma nincs adat"
        return "Mélyalvás az elmúlt 7 napban: átlag \(n.average) perc, a legjobb \(n.best) perc, \(today)"
    }
}
