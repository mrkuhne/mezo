import SwiftUI
import BoopCore
import BoopDesign

/// **The Alvás page in Atlas · Porcelán** (row 24b, `mezo-r36n9.421.16`). Owner, 2026-12-19: the same calm
/// shape as the Súly page, no inner tabs. Top to bottom: the sleep score's dial beside the waking scene with the
/// headline; the night card (opens the night's details: `onLink(.sleep)` → the shared `SleepSheet` door →
/// `PAlvasNightSheet`); Atlas's sentence; two doors — the deep sleep's 7 days (a drawer, with what moved it) and the
/// nights week by week (a page); the pulse; tonight's short path with the bedtime reminder; ask Atlas. The same brief
/// and context as the old room; no new logic. Opened by `AlvasRoom` when the switch is on, so every entry lands
/// here. Not the sleep *score* page (`PScoreDetailPage`, row 8).
struct PAlvasPage: View {
    let brief: Brief
    let ctx: MaiContext
    let onLink: (Brief.Link) -> Void
    let onBack: () -> Void

    @Environment(\.openDestination) private var openDestination
    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var info = false
    @State private var deepOpen = false
    @State private var historyOpen = false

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
            VStack(spacing: PC.gap * 2) {
                nightCard
                if !c.sentence.isEmpty { PCAtlasNote(text: c.sentence) }
                doors
                pulse
                tonight
                PSulyAsk(title: "Kérdezd Atlast az alvásodról", ask: ask)
            }
        }
        .sheet(isPresented: $info) { PScoreInfoSheet(kind: .alvas).pcSheetStyle() }
        .sheet(isPresented: $deepOpen) { PAlvasDeepSheet(brief: brief, ask: ask).pcSheetStyle([.large]) }
        .navigationDestination(isPresented: $historyOpen) {
            PAlvasHistoryPage(brief: brief, onBack: { historyOpen = false })
        }
        .task { await vitals?.load() }
        .toolbar(.hidden, for: .navigationBar)
        #if DEBUG
        .onAppear {
            switch UserDefaults.standard.string(forKey: "alvasOpen") {
            case "mely": deepOpen = true
            case "elozmenyek": historyOpen = true
            default: break
            }
        }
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

    // MARK: - The night

    /// The lead card, raised because it opens the night's details: the night's length, its deep part with the week's
    /// direction, the resting pulse (the clock times are spoken here and shown in „Mit tehetsz").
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
                        // the clock times stand in „Mit tehetsz" (Elalvás · Ébredés), never twice on one page
                        Spacer(minLength: 0).frame(maxWidth: .infinity)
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

    // MARK: - The doors

    /// The deep sleep's week (bars in a drawer) and the nights week by week (a page); side by side, stacked at the
    /// largest text sizes.
    @ViewBuilder private var doors: some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: PC.gap) { deepDoor; historyDoor }
        } else {
            HStack(alignment: .top, spacing: PC.gap) { deepDoor; historyDoor }
        }
    }

    private var deepDoor: some View {
        let values = brief.day.deepSleepWeek
        let w = weekSeries(values)
        let n = Self.weekNumbers(values)
        return Button { deepOpen = true } label: {
            PCTile {
                VStack(alignment: .leading, spacing: 10) {
                    doorHead("Mélyalvás")
                    if let w {
                        PCWeekBars(values: w.values, labels: Array(repeating: "", count: w.values.count), hue: Self.hue, average: w.average)
                            .frame(height: 54)
                    } else {
                        Color.clear.frame(height: 54)
                    }
                    Text(n.map { "átlag \($0.average) p · 7 nap" } ?? "kevés még az adat")
                        .font(PCFont.footnote).foregroundStyle(PC.ink2).lineLimit(1).minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.weekSpoken(values) + ". Megnyitja, mi hatott rá.")
        .accessibilityAddTraits(.isButton)
    }

    private var historyDoor: some View {
        let nights = vitals?.nights ?? []
        let last7 = nights.suffix(7).map(\.minutes).filter { $0 > 0 }
        let avg = last7.isEmpty ? nil : last7.reduce(0, +) / last7.count
        return Button { historyOpen = true } label: {
            PCTile {
                VStack(alignment: .leading, spacing: 10) {
                    doorHead("Előzmények")
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(avg.map { hoursMinutes($0) } ?? "–").font(PCFont.number(30, .semibold, relativeTo: .title))
                            .foregroundStyle(avg == nil ? PC.ink3 : PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .frame(height: 54, alignment: .bottom)
                    Text(avg == nil ? "hétről hétre" : "7 éjszaka átlaga").font(PCFont.footnote).foregroundStyle(PC.ink2)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Előzmények: " + (avg.map { "az elmúlt hét átlaga \(hoursMinutes($0))" } ?? "még nincs adat")
                            + ". Megnyitja az éjszakáidat hétről hétre.")
        .accessibilityAddTraits(.isButton)
    }

    private func doorHead(_ title: String) -> some View {
        HStack {
            Text(title).font(PCFont.tile).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3)
        }
    }

    @ViewBuilder private var pulse: some View {
        if !HiddenAreas.isHidden(.pulzus) {
            Button { ctx.drill(.pulzus) } label: {
                PCTray { PCShelfRow(symbol: "heart.fill", hue: .load, title: "Pulzus", line: "Nyugalmi és napi pulzus", opens: true) }
            }
            .buttonStyle(PCPress())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Pulzus: nyugalmi és napi pulzus")
            .accessibilityAddTraits(.isButton)
        }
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
