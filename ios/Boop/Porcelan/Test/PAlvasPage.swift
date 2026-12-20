import SwiftUI
import BoopCore
import BoopDesign

/// **The Alvás page in Atlas · Porcelán** (row 24b, `mezo-r36n9.421.16`). Owner, 2026-12-19: the same calm
/// shape as the Súly page, no inner tabs. Top to bottom: three small cards beside the waking scene — the night (opens
/// the night's details: `onLink(.sleep)` → the shared `SleepSheet` door → `PAlvasNightSheet`), the deep sleep (its
/// 7 days in a drawer, with what moved it), the week's average (the nights week by week on a page); one card with the
/// score, the headline and Atlas's sentence (opens the chat); the resting pulse; tonight's short path with the
/// bedtime reminder. The same brief
/// and context as the old room; no new logic. Opened by `AlvasRoom` when the switch is on, so every entry lands
/// here. Not the sleep *score* page (`PScoreDetailPage`, row 8).
struct PAlvasPage: View {
    let brief: Brief
    let ctx: MaiContext
    let onLink: (Brief.Link) -> Void
    let onBack: () -> Void

    @Environment(\.openDestination) private var openDestination
    @Environment(\.openAccount) private var openAccount
    @Environment(\.openBell) private var openBell
    @Environment(CsengoModel.self) private var csengo: CsengoModel?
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
                // back on the left; the explainer, the bell and the settings on the right, as on the Súly page
                PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onBack)
                Spacer(minLength: 8)
                PCRoundButton("info", label: "Mit jelent ez a pontszám?", size: 40) { info = true }
                PCBellButton(count: csengo?.count ?? 0) { openBell() }
                PCRoundButton("gearshape", label: "Beállítások", size: 40, weight: .regular) { openAccount() }
            }
            .frame(height: 48)
        } content: {
            top
            VStack(spacing: PC.gap * 2) {
                status(c)
                pulse
                tonight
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

    // MARK: - The top: three small cards beside the waking scene (the Súly page's shape)

    private var top: some View {
        let figure = !typeSize.isAccessibilitySize
        return HStack(alignment: .top, spacing: 0) {
            VStack(spacing: 16) { nightCard; deepCard; historyCard }
                .frame(maxWidth: figure ? 204 : .infinity)
            if figure { Spacer(minLength: 0) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .bottomTrailing) {
            if figure {
                PCHeadFigure("ebredes", height: 336, maxWidth: 230, melts: true)
                    .offset(x: 18, y: 8)
            }
        }
    }

    /// The night's length; opens the night's details (`onLink(.sleep)` → the shared `SleepSheet` door).
    private var nightCard: some View {
        let s = brief.day.sleep
        let spoken = [s.map { "Az éjszaka: \(hoursMinutes($0.totalMin)) alvás" } ?? "Az éjszaka: nincs alvásadat",
                      s?.bedtime.map { "\($0)-kor aludtál el" }, s?.wakeup.map { "\($0)-kor ébredtél" }]
            .compactMap { $0 }.joined(separator: ", ")
        return PSulyStatCard(symbol: "bed.double.fill", hue: Self.hue, word: "Az éjszaka",
                             value: s.map { hoursMinutes($0.totalMin) } ?? "–", unit: nil,
                             spoken: spoken + ". Megnyitja: \(DrillText.sleepDetail).", action: { onLink(.sleep) })
    }

    /// The night's deep part, coloured by the week's direction; opens the deep sleep's 7 days.
    private var deepCard: some View {
        let deep = brief.day.sleep?.deepMin
        let trend = Self.deepTrend(deep, week: brief.day.deepSleepWeek)
        return PSulyStatCard(symbol: "moon.fill", hue: Self.hue, word: "Mély alvás",
                             value: deep.map { "\($0)" } ?? "–", unit: deep == nil ? nil : "perc",
                             valueColor: trend > 0 ? PC.better : trend < 0 ? PC.worse : PC.ink,
                             spoken: Self.weekSpoken(brief.day.deepSleepWeek) + ". Megnyitja, mi hatott rá.",
                             action: { deepOpen = true })
    }

    /// The last seven nights' average; opens the nights week by week.
    private var historyCard: some View {
        let last7 = (vitals?.nights ?? []).suffix(7).map(\.minutes).filter { $0 > 0 }
        let avg = last7.isEmpty ? nil : last7.reduce(0, +) / last7.count
        return PSulyStatCard(symbol: "calendar", hue: Self.hue, word: "Heti átlag",
                             value: avg.map { hoursMinutes($0) } ?? "–", unit: nil,
                             spoken: "Előzmények: " + (avg.map { "az elmúlt hét átlaga \(hoursMinutes($0))" } ?? "még nincs adat")
                                + ". Megnyitja az éjszakáidat hétről hétre.",
                             action: { historyOpen = true })
    }

    // MARK: - How the night went, in one card

    /// The score in its small dial, the headline beside it and Atlas's sentence under it; tapping opens the chat
    /// (it replaces the „Kérdezd Atlast" button, as on the Súly page).
    private func status(_ c: MaiCopy) -> some View {
        Button(action: ask) {
            PCTile(padding: 20) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .center, spacing: 14) {
                        PCDial(value: c.score.map(Double.init), hue: Self.hue, size: 64, valueText: c.score.map { "\($0)" } ?? "–",
                               accessibilityName: "Alvás pontszám")
                        Text(c.headline).font(PText.title).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if !c.sentence.isEmpty {
                        Text(c.sentence).font(PText.row).foregroundStyle(PC.ink2).lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([c.score.map { "Alvás pontszám: \($0) a százból" } ?? "Alvás pontszám: nincs mai adat",
                             c.headline, c.sentence.isEmpty ? nil : c.sentence].compactMap { $0 }.joined(separator: ". "))
        .accessibilityHint("Megnyitja a beszélgetést Atlasszal.")
        .accessibilityAddTraits(.isButton)
    }

    /// The resting pulse (it was a row of the old night card) and the door to the pulse page while that is visible.
    @ViewBuilder private var pulse: some View {
        let hr = brief.day.restingHrWeek.last ?? nil
        let open = !HiddenAreas.isHidden(.pulzus)
        if hr != nil || open {
            Button { if open { ctx.drill(.pulzus) } } label: {
                PCTray {
                    PCShelfRow(symbol: "heart.fill", hue: .load, title: hr.map { "Nyugalmi pulzus \($0)" } ?? "Pulzus",
                               line: open ? "Nyugalmi és napi pulzus" : nil, opens: open)
                }
            }
            .buttonStyle(PCPress())
            .disabled(!open)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel((hr.map { "Nyugalmi pulzus \($0)" } ?? "Pulzus") + (open ? ". Megnyitja a nyugalmi és napi pulzust." : ""))
            .accessibilityAddTraits(open ? .isButton : [])
        }
    }

    // MARK: - Ma este (the area's short path)

    @ViewBuilder private var tonight: some View {
        let steps = withReminder(PathBuilder.steps(for: .alvas, brief: brief, now: ctx.now, evening: ctx.evening),
                                 time: ctx.reminder.isOn ? ctx.reminder.time : nil)
        VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead("Mit tehetsz")
            // the steps as cards to swipe (owner 2026-12-19: lists become cards), the bedtime reminder under them
            if !steps.isEmpty {
                PCCarousel(items: steps, pageWidthFraction: 0.7) { st in
                    PCTile(padding: 18) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .center) {
                                PCGlyphSeat(vkSymbol(st.glyph), hue: st.done ? Self.hue : .neutral, size: 40)
                                Spacer(minLength: 8)
                                Text(st.time).font(PCFont.number(22, .semibold, relativeTo: .title3)).monospacedDigit()
                                    .foregroundStyle(st.done ? PC.ink3 : PC.ink)
                            }
                            Text(st.title).font(PText.strong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                            if !st.sub.isEmpty {
                                Text(st.sub).font(PText.small).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                            }
                            stepExtra(st)
                        }
                        .frame(maxWidth: .infinity, minHeight: typeSize.isAccessibilitySize ? nil : 132, alignment: .topLeading)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityValue(st.done ? "megtörtént" : "tervezett")
                }
            }
            // the area's bedtime reminder (the old icon grid's „Lefekvés" and the step's „Emlékeztess")
            PCTray {
                PCSwitchRow("Lefekvés emlékeztető",
                            line: ctx.reminder.isOn ? (ctx.reminder.time.map { reminderPillTitle($0) } ?? "Bekapcsolva") : "Kikapcsolva",
                            symbol: ctx.reminder.isOn ? "bell.fill" : "bell.slash.fill",
                            isOn: Binding(get: { ctx.reminder.isOn }, set: { if $0 != ctx.reminder.isOn { ctx.toggleReminder() } }))
                    .padding(.horizontal, 18).padding(.vertical, 6)
            }
        }
    }

    @ViewBuilder private func stepExtra(_ st: PathStep) -> some View {
        switch st.id {
        case "sleep-night":
            if let s = brief.day.sleep, !roomShowsHypnogram(s) {
                Text("Az alvásszakaszaidat erről az éjszakáról nem látom.").font(PText.small).foregroundStyle(PC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case "bedtime", "wind-down":
            if !brief.tonightTip.isEmpty {
                Text(brief.tonightTip).font(PText.small).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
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
