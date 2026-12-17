import SwiftUI
import BoopCore
import BoopDesign

/// The Alvás room in Atlas · Zúzmara (the Codex round, mezo-r36n9.439), mounted by `AlvasRoom` when `ZMLook.isOn`.
/// The same brief, data and actions as the classic room — the night (tap = „Az éjszaka részletei"), the score and its
/// information sheet, the stages, deep sleep against the week, resting pulse, the bedtime reminder's switch, the week
/// of deep sleep and what affected it, the days behind it, tonight's short path, ask Atlas — drawn as the frost kit:
/// the night in a slate tile with the stage lanes („Alvásfázisok"), the stage shares as dotted bars, then tabs.
struct ZMTestAlvasRoom: View {
    let brief: Brief
    let ctx: MaiContext
    let onLink: (Brief.Link) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.closeRoom) private var closeRoom
    @Environment(\.openDestination) private var openDestination
    @Environment(\.dynamicTypeSize) private var type
    @State private var tab = 0
    @State private var info = false

    private static let tabs = ["Éjszaka", "Hét", "Előzmények"]

    var body: some View {
        let c = maiCopy(brief, .alvas)
        ScrollView {
            VStack(alignment: .leading, spacing: ZM.gap) {
                Text("Alvás").font(.system(.largeTitle, design: .serif).weight(.medium)).foregroundStyle(ZM.ink)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 62)
                night(c).zmReveal(0)
                ZMPillToggle(Self.tabs, selection: $tab)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .frame(maxWidth: .infinity).padding(.vertical, 4)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Nézet")
                Group {
                    switch tab {
                    case 1: week
                    case 2: days
                    default: tonightTab
                    }
                }
                .zmReveal(1)
                path
            }
            .padding(.horizontal, ZM.margin)
            .padding(.bottom, ZM.bottomClearance + 24)
        }
        .scrollIndicators(.hidden)
        .background { ZMGround() }
        .overlay(alignment: .top) {
            HStack {
                ZMCoinButton(.back, label: "Vissza") { if let closeRoom { closeRoom() } else { dismiss() } }
                Spacer()
                ZMCoinButton(.book, label: "Mit jelent ez a pontszám?") { info = true }
            }
            .padding(.horizontal, ZM.margin).padding(.top, 6)
        }
        .toolbar(.hidden, for: .navigationBar)
        .background(RoomSwipeBack().frame(width: 0, height: 0).accessibilityHidden(true))
        .sheet(isPresented: $info) { ScoreInfoSheet(kind: .alvas).vkSheetStyle() }
        .vkScheme()
        #if DEBUG
        .onAppear {
            if let t = UserDefaults.standard.string(forKey: "previewRoomTab") {
                tab = ["Ma": 0, "Éjszaka": 0, "Hét": 1, "Előzmények": 2][t] ?? 0
            }
        }
        #endif
    }

    // MARK: - the night

    /// The night in one slate tile (dark in both appearances): bed–wake times, the length, the score coin, Atlas's
    /// headline, then the stage lanes when the night has stages — or the note that it has none. Tap = the night's details.
    private func night(_ c: MaiCopy) -> some View {
        let s = brief.day.sleep
        return Button { onLink(.sleep) } label: {
            ZMTile(.slate, padding: 18) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 7) {
                                ZMGlyphView(.sleep, size: 15).zmInk(.accent)
                                if let s, let bed = s.bedtime, let wake = s.wakeup {
                                    Text("\(bed) – \(wake)").font(.caption.weight(.semibold).monospacedDigit()).tracking(1)
                                        .zmInk(.secondary)
                                }
                            }
                            ZMNumeral(s.map { zmNightLength($0.totalMin) } ?? "–", size: 46)
                            if !c.headline.isEmpty {
                                Text(c.headline).font(.system(.headline, design: .serif).weight(.medium)).zmInk(.primary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        Spacer(minLength: 0)
                        ZMCoin(c.score.map { "\($0)" } ?? "–", label: nil, progress: c.score.map { Double($0) / 100 },
                               style: .outline, size: 58)
                            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                    }
                    if let s, !s.hypnogram.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            ZMLabel("Alvásfázisok")
                            ZMStageLanes(s.hypnogram.map { .init(stage: $0.stage, minutes: Double($0.minutes)) },
                                         startHour: s.bedtime.flatMap(zmHour))
                                .frame(height: 140)
                                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                        }
                    } else if s != nil {
                        Text("Az alvásszakaszaidat erről az éjszakáról nem látom.").font(.footnote).zmInk(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(.rect)
        }
        .buttonStyle(ZMPressStyle())
        // the slate stays dark in both appearances: the lanes and their colours are drawn for a dark ground
        .environment(\.colorScheme, .light)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(nightLabel(c))
        .accessibilityHint("Megnyitja " + DrillText.sleepDetail.lowercased())
        .accessibilityAddTraits(.isButton)
    }

    private func nightLabel(_ c: MaiCopy) -> String {
        var parts = ["Tegnap éjjel"]
        if let s = brief.day.sleep {
            parts.append(zmTestSpokenSleep(zmNightLength(s.totalMin)))
            if let b = s.bedtime, let w = s.wakeup { parts.append("\(b) és \(w) között") }
            if !s.hypnogram.isEmpty { parts.append("Alvásszakaszok rajzolva") }
        } else { parts.append("nincs éjszaka") }
        parts.append(c.score.map { "Alvás pontszám: \($0) a százból" } ?? "Alvás pontszám: nincs mai adat")
        if !c.headline.isEmpty { parts.append(c.headline) }
        if !c.sentence.isEmpty { parts.append(c.sentence) }
        return parts.joined(separator: ". ")
    }

    // MARK: - Éjszaka

    @ViewBuilder private var tonightTab: some View {
        if let s = brief.day.sleep { shares(s) }
        if HiddenAreas.isHidden(.pulzus) {
            bedtimeTile
        } else {
            ZMPair { bedtimeTile } b: {
                ZMTapTile(.milk, padding: 14, label: "Nyugalmi pulzus: " + (restingHr.map { "\($0) ütés percenként" } ?? "nincs adat"),
                          hint: "Megnyitja a pulzus részleteit", action: { ctx.drill(.pulzus) }) {
                    smallTile(glyph: .heart, title: "Pulzus", value: restingHr.map { "\($0)" } ?? "–", unit: "/perc", on: nil)
                }
            }
        }
        ask("Kérdezd Atlast az alvásodról")
    }

    private var bedtimeLabel: String {
        ctx.reminder.isOn ? "Lefekvés emlékeztető \(ctx.reminder.time ?? "")-kor, bekapcsolva" : "Lefekvés emlékeztető kikapcsolva"
    }

    /// The bedtime reminder: the bell, its time, a switch-like mark (tap toggles it, as the classic icon button).
    private var bedtimeTile: some View {
        ZMTapTile(.milk, padding: 14, label: bedtimeLabel, hint: "Ki- vagy bekapcsolja a lefekvés emlékeztetőt",
                  action: ctx.toggleReminder) {
            smallTile(glyph: .bell, title: "Lefekvés", value: ctx.reminder.isOn ? (ctx.reminder.time ?? "Be") : "Ki",
                      on: ctx.reminder.isOn)
        }
    }

    /// A small value tile: glyph and name, the value; `on` draws a switch-like mark (nil = none).
    private func smallTile(glyph: ZMGlyph, title: String, value: String, unit: String? = nil, on: Bool?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                ZMGlyphView(glyph, size: 16).zmInk(.accent)
                ZMLabel(title)
                Spacer(minLength: 0)
                if let on {
                    Capsule().fill(on ? ZM.good : ZM.frost).frame(width: 34, height: 20)
                        .overlay(alignment: on ? .trailing : .leading) { Circle().fill(.white).padding(2.5) }
                        .animation(ZMMotion.component, value: on)
                }
            }
            ZMNumeral(value, unit: unit, size: 28).opacity(on == false ? 0.55 : 1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Each stage's share of the night as a dotted bar (light, deep, REM, awake — the ones the night has), deep sleep
    /// with its arrow against the week before.
    @ViewBuilder private func shares(_ s: Brief.Sleep) -> some View {
        let rows: [(name: String, min: Int, lane: Int)] = [("Könnyű", s.lightMin, 1), ("Mély", s.deepMin, 2), ("REM", s.remMin, 3),
                                                           ("Ébren", s.awakeMin, 0)]
            .compactMap { r in r.1.map { (name: r.0, min: $0, lane: r.2) } }
        let total = Double(max(rows.map(\.min).reduce(0, +), 1))
        if !rows.isEmpty {
            ZMTile(.slate, padding: 18) {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(rows, id: \.name) { r in
                        VStack(alignment: .leading, spacing: 7) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(r.name).font(.subheadline.weight(.medium)).zmInk(.primary)
                                if r.lane == 2, let t = deepTrend(s.deepMin) {
                                    ZMTestArrow(up: t, size: 12).foregroundStyle(t ? Color(red: 0.49, green: 0.78, blue: 0.70) : Color(red: 0.90, green: 0.66, blue: 0.51))
                                }
                                Spacer(minLength: 6)
                                Text(zmNightLength(r.min)).font(.subheadline.monospacedDigit()).zmInk(.secondary)
                            }
                            ZMDotBar(Double(r.min) / total, tint: ZMStageLanes.laneColors[r.lane])
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(r.name): \(zmTestSpokenSleep(zmNightLength(r.min)))"
                                            + (r.lane == 2 ? deepWords(s.deepMin) : ""))
                    }
                }
            }
            .environment(\.colorScheme, .light)
        }
    }

    private func deepTrend(_ deep: Int?) -> Bool? {
        guard let deep, let d = deepDelta(deep: deep, week: brief.day.deepSleepWeek), d != 0 else { return nil }
        return d > 0
    }

    private func deepWords(_ deep: Int?) -> String {
        guard let deep, let d = deepDelta(deep: deep, week: brief.day.deepSleepWeek) else { return "" }
        return ", \(signed(d, unit: " perc")) a heti átlaghoz"
    }

    private var restingHr: Int? { brief.day.restingHrWeek.last ?? nil }

    // MARK: - Hét

    @ViewBuilder private var week: some View {
        let values = brief.day.deepSleepWeek
        ZMTile(.slate, padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    ZMLabel("Mélyalvás · 7 nap")
                    Spacer()
                    if let avg = weekSeries(values)?.average {
                        Text("Ø \(Int(avg.rounded())) p").font(.caption.weight(.semibold).monospacedDigit()).zmInk(.secondary)
                    }
                }
                if let w = weekSeries(values) {
                    let hi = max(w.values.compactMap { $0 }.max() ?? 1, 1)
                    ZMBars(w.values.map { ($0 ?? 0) / hi }, highlight: w.values.count - 1,
                           labels: weekLabels(endingOn: brief.date, count: w.values.count),
                           dashed: Set(w.values.indices.filter { w.values[$0] == nil }))
                        .frame(height: 140)
                        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                } else {
                    Text(DrillText.noWeek).font(.subheadline).zmInk(.secondary)
                }
            }
        }
        .environment(\.colorScheme, .light)   // dark slate in both appearances, as the night above
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(weekLabel(values))
        weekNumbers(values)
        if !brief.day.observations.isEmpty {
            ZMTile(.topic(.sleep), padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    ZMLabel("Ami hatott rá")
                    ForEach(Array(brief.day.observations.enumerated()), id: \.offset) { k, o in
                        if k > 0 { Rectangle().fill(ZM.hairline).frame(height: 1) }
                        let p = observationParts(o)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(o.bold).font(.system(.headline, design: .serif).weight(.medium)).foregroundStyle(ZM.ink)
                            Text("\(p.lead)\(o.bold)\(p.tail)").font(.subheadline).foregroundStyle(ZM.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        ask("Kérdezd Atlast, mitől alszol jobban")
    }

    private func weekLabel(_ values: [Int?]) -> String {
        let names = weekLabels(endingOn: brief.date, count: values.count)
        let parts = values.enumerated().map { i, v in "\(names.indices.contains(i) ? names[i] : ""): \(v.map { "\($0) perc" } ?? "nincs adat")" }
        return "Mélyalvás, 7 nap. " + parts.joined(separator: ", ")
    }

    /// The week's average, its best day and today — three numbers, today's arrow against the average.
    @ViewBuilder private func weekNumbers(_ values: [Int?]) -> some View {
        let known = values.compactMap { $0 }
        if !known.isEmpty {
            let average = Int((Double(known.reduce(0, +)) / Double(known.count)).rounded())
            let today = values.last ?? nil
            ZMTile(.milk, padding: 14) {
                HStack(alignment: .top, spacing: 8) {
                    stat("\(average)", "heti átlag")
                    stat("\(known.max() ?? 0)", "a hét legjobbja")
                    stat(today.map { "\($0)" } ?? "–", "ma", up: today.flatMap { $0 == average ? nil : $0 > average })
                }
            }
        }
    }

    private func stat(_ value: String, _ name: String, up: Bool? = nil) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                ZMNumeral(value, unit: "p", size: 26)
                if let up { ZMTestArrow(up: up, size: 12).foregroundStyle(up ? ZM.good : ZM.watch) }
            }
            Text(name).font(.caption).zmInk(.tertiary).lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name): \(value) perc" + (up.map { $0 ? ", az átlag fölött" : ", az átlag alatt" } ?? ""))
    }

    // MARK: - Előzmények

    @ViewBuilder private var days: some View {
        let rows = Array(drillDays(.alvas, brief).reversed())       // today on top
        if rows.isEmpty {
            ZMEmptyTile(glyph: .calendar, title: "Még nincs mit sorba tennem",
                        text: "Néhány nap adat után itt sorakoznak a napjaid, a legfrissebb elöl.", action: nil)
        } else {
            ZMTile(.milk, padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    ZMLabel("Mély alvás · napok")
                    ForEach(rows, id: \.day) { r in
                        HStack(spacing: 12) {
                            Text(r.day).font(.subheadline.weight(r.today ? .semibold : .regular)).foregroundStyle(ZM.ink)
                                .frame(width: 92, alignment: .leading).lineLimit(1).minimumScaleFactor(0.7)
                            ZMMeter(r.fill, tint: r.today ? ZMTopic.sleep.ink : ZM.steel)
                            Text(r.value).font(.subheadline.monospacedDigit()).foregroundStyle(ZM.ink2)
                                .frame(width: 52, alignment: .trailing)
                        }
                        .frame(minHeight: 28)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(r.day): \(r.value)")
                    }
                }
            }
        }
        ask("Kérdezd Atlast a hosszú távú alvásodról")
    }

    // MARK: - Ma este (the area's short path)

    @ViewBuilder private var path: some View {
        let steps = withReminder(PathBuilder.steps(for: .alvas, brief: brief, now: ctx.now, evening: ctx.evening),
                                 time: ctx.reminder.isOn ? ctx.reminder.time : nil)
                    .filter { $0.id != "sleep-night" }   // the night tile above already says whether stages exist
        if !steps.isEmpty {
            ZMSectionHead("Mit tehetsz").padding(.top, 8)
            ZMTile(.milk, padding: 16) {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(steps.enumerated()), id: \.element.id) { k, st in
                        if k > 0 { Rectangle().fill(ZM.hairline).frame(height: 1) }
                        step(st)
                    }
                }
            }
        }
    }

    private func step(_ st: PathStep) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(st.time).font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(st.done ? ZM.ink3 : ZMTopic.sleep.ink)
                    .frame(width: 50, alignment: .leading)
                VStack(alignment: .leading, spacing: 3) {
                    Text(st.title).font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink)
                    if !st.sub.isEmpty {
                        Text(st.sub).font(.footnote).foregroundStyle(ZM.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                if st.done { ZMGlyphView(.check, size: 15, weight: 2).foregroundStyle(ZM.good).accessibilityLabel("kész") }
            }
            .accessibilityElement(children: .combine)
            if st.id == "bedtime" || st.id == "wind-down" {
                if !brief.tonightTip.isEmpty {
                    Text(brief.tonightTip).font(.zmVoice).foregroundStyle(ZM.ink2).fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, 62)
                }
                if reminderTarget(brief) != nil {
                    HStack {
                        Spacer().frame(width: 50)
                        if ctx.reminder.isOn, let time = ctx.reminder.time {
                            ZMButton(reminderPillTitle(time), glyph: .bell, kind: .quiet, action: ctx.toggleReminder)
                        } else {
                            ZMButton("Emlékeztess", glyph: .bell, kind: .primary, action: ctx.toggleReminder)
                        }
                    }
                }
            }
        }
    }

    private func ask(_ title: String) -> some View {
        ZMTile(.milk, padding: 8) {
            ZMRowLink(title, glyph: .atlas) { openDestination(.chat) }.padding(.horizontal, 8)
        }
    }
}

/// „7 ó 12 p" from minutes.
func zmNightLength(_ minutes: Int) -> String { "\(minutes / 60) ó \(minutes % 60) p" }

/// „23:05" → 23.083 (fractional hours); nil when unreadable.
func zmHour(_ hm: String) -> Double? {
    let p = hm.split(separator: ":").compactMap { Double($0) }
    return p.count >= 2 ? p[0] + p[1] / 60 : nil
}
