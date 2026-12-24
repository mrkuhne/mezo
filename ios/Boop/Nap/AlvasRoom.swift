import SwiftUI
import BoopCore
import BoopDesign

/// The Alvás room in the new look (S6 `mezo-r36n9.288.10`, spec §11): back and info, the lit violet head with the
/// sleep score's ring, the headline and Boop's sentence, then Ma · Hét · Előzmények. The same data and actions as
/// `AreaRoom`'s Alvás branch (night card → „Az éjszaka részletei", the three numbers, the hypnogram, the area's icon
/// buttons, the week of deep sleep, what affected it, the days behind it, tonight's short path with the bedtime
/// reminder's switch, ask Boop). The other `AreaRoom` hues are hidden areas and keep the old page.
struct AlvasRoom: View {
    let brief: Brief
    let ctx: MaiContext
    let onLink: (Brief.Link) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.closeRoom) private var closeRoom
    @Environment(\.openDestination) private var openDestination
    @State private var selected = "Ma"
    @State private var info = false

    private static let hue = VK.alvas2

    /// The shared door (row 24b, `mezo-r36n9.421.16`): with the „Új kinézet" switch on every entry of the room (the
    /// Test page's card, a habit, the chat, an old page's drill) lands on the Porcelán page; off, the room is unchanged.
    var body: some View {
        if PCLook.on {
            PAlvasPage(brief: brief, ctx: ctx, onLink: onLink, onBack: back)
        } else {
            room
        }
    }

    private var room: some View {
        let c = maiCopy(brief, .alvas)
        return ScrollView {
            VStack(spacing: VK.gap) {
                hero(c)
                VStack(spacing: VK.gap) {
                    VKSegments(["Ma", "Hét", "Előzmények"], selected: $selected)
                    switch selected {
                    case "Ma": ma
                    case "Hét": het
                    default: elozmenyek
                    }
                    tonight
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 120)
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
        .vkPageBar(onBack: back) { VKRoundButton("info.circle", label: "Mit jelent ez a pontszám?") { info = true } }
        .toolbar(.hidden, for: .navigationBar)
        .background(RoomSwipeBack().frame(width: 0, height: 0).accessibilityHidden(true))
        .sheet(isPresented: $info) {
            ScoreInfoSheet(kind: .alvas)
                .vkSheetStyle()
        }
        .vkScheme()
        #if DEBUG
        .onAppear { if let t = UserDefaults.standard.string(forKey: "previewRoomTab") { selected = t } }
        #endif
    }

    private func back() { if let closeRoom { closeRoom() } else { dismiss() } }

    // MARK: - Head

    private func hero(_ c: MaiCopy) -> some View {
        VStack(spacing: 12) {
            VKPageHead("Alvás", line: "Tegnap éjjel").padding(.top, 6).padding(.horizontal, -4)
            // the app's one dial (owner 2026-12-07, `.288.16`)
            PCBeside("ebredes") {
                VKDialRing(value: c.score.map(Double.init), word: nil, hue: .alvas,
                           state: c.score == nil ? .nodata : .normal, size: 190, accessibilityName: "Alvás pontszám")
                    .frame(height: 196)
            }
            .padding(.top, 4)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(c.score.map { "Alvás pontszám: \($0) a százból" } ?? "Alvás pontszám: nincs mai adat")
            VStack(spacing: 4) {
                Text(c.headline).font(.title3.weight(.bold)).foregroundStyle(VK.ink).multilineTextAlignment(.center)
                if !c.sentence.isEmpty {
                    Text(c.sentence).font(.subheadline).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20).padding(.bottom, 24)
        .background { VKHeroPanel(tone: c.score == nil ? .nodata : .alvas) }
    }

    // MARK: - Ma

    @ViewBuilder private var ma: some View {
        let s = brief.day.sleep
        VKTintCard(hue: Self.hue) {
            VStack(alignment: .leading, spacing: 10) {
                VKGlossCardHead(symbol: "moon.stars.fill", art: "ikon-sleep", hue: Self.hue, title: "Az éjszaka", arrow: false)
                Text(maiCopy(brief, .alvas).headline).font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                Text(nightSub).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                VKButton(DrillText.sleepDetail, primary: false) { onLink(.sleep) }.padding(.top, 4)
            }
        }
        VKStatRow([
            VKStat(value: s.map { hoursMinutes($0.totalMin) }, label: "alvás", hot: true),
            VKStat(value: s?.deepMin.map { "\($0)" }, unit: "p", label: "mély alvás",
                   trend: deepTrend(s?.deepMin, week: brief.day.deepSleepWeek), upIsGood: true),
            VKStat(value: restingHr.map { "\($0)" }, unit: "bpm", label: brief.day.pulseTitle.lowercased()),
        ], hue: Self.hue)
        if let s, roomShowsHypnogram(s) {
            VKTintCard(hue: Self.hue) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Az éjszaka menete").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    VKHypnogram(segments: s.hypnogram.map { (stage: $0.stage, minutes: Double($0.minutes)) })
                        .frame(height: 110)
                        .accessibilityLabel("Alvásszakaszok")
                    HStack { Text(s.bedtime ?? "–"); Spacer(); Text(s.wakeup ?? "–") }
                        .font(.caption.weight(.medium)).monospacedDigit().foregroundStyle(VK.ink3)
                    Text("A lejjebb lévő szakaszok a mély alvás.").font(.footnote).foregroundStyle(VK.ink2)
                }
            }
        }
        VKIconGrid(title: "Az alvás terület", items: menu, columns: max(3, menu.count))
        VKAskRow("Kérdezd meg Boopot az alvásodról") { openDestination(.chat) }
    }

    private var menu: [VKIconItem] {
        let bedtime: String = ctx.reminder.isOn ? "Emlékeztető \(ctx.reminder.time ?? "")-kor" : "Emlékeztető kikapcsolva"
        var items = [
            VKIconItem(icon: ctx.reminder.isOn ? "bell.fill" : "bell.slash.fill", hue: Self.hue, name: "Lefekvés", sub: bedtime) {
                ctx.toggleReminder()
            },
            VKIconItem(icon: "calendar", hue: Self.hue, name: "Előzmények", sub: "A hét napjai") { selected = "Előzmények" },
            VKIconItem(icon: "heart.fill", hue: VK.worse, name: "Pulzus", sub: "Nyugalmi és napi pulzus") { ctx.drill(.pulzus) },
            VKIconItem(icon: "sparkles", hue: VK.terheles2, name: "Mi hat rá", sub: "Amit a számaidban látok") { selected = "Hét" },
        ]
        if HiddenAreas.isHidden(.pulzus) { items.removeAll { $0.id == "Pulzus" } }
        return items
    }

    // MARK: - Hét

    @ViewBuilder private var het: some View {
        let values = brief.day.deepSleepWeek
        VKTintCard(hue: Self.hue) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Mélyalvás · 7 nap").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                if let w = weekSeries(values) {
                    VKWeekBars(values: w.values, labels: weekLabels(endingOn: brief.date, count: w.values.count), unit: "p",
                               hue: Self.hue, average: w.average)
                        .frame(height: 150)
                    Text("Balról jobbra a hét napjai; az utolsó oszlop a mai, a szaggatott vonal az átlag.")
                        .font(.footnote).foregroundStyle(VK.ink3)
                } else {
                    Text(DrillText.noWeek).font(.subheadline).foregroundStyle(VK.ink2)
                }
            }
        }
        weekNumbers(values, unit: "p")
        if !brief.day.observations.isEmpty {
            VKTintCard(hue: Self.hue) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Ami hatott rá").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    ForEach(Array(brief.day.observations.enumerated()), id: \.offset) { k, o in
                        if k > 0 { Rectangle().fill(VK.hairline).frame(height: 1) }
                        let p = observationParts(o)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(o.bold).font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                            Text("\(p.lead)\(o.bold)\(p.tail)").font(.subheadline).foregroundStyle(VK.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        VKAskRow("Kérdezd meg Boopot, mitől alszol jobban") { openDestination(.chat) }
    }

    /// The three numbers a week is read by: the average, the best day and today against them.
    @ViewBuilder private func weekNumbers(_ values: [Int?], unit: String) -> some View {
        let known = values.compactMap { $0 }
        if !known.isEmpty {
            let average = Int((Double(known.reduce(0, +)) / Double(known.count)).rounded())
            let today = values.last ?? nil
            VKStatRow([
                VKStat(value: "\(average)", unit: unit, label: "heti átlag"),
                VKStat(value: "\(known.max() ?? 0)", unit: unit, label: "a hét legjobbja"),
                VKStat(value: today.map { "\($0)" }, unit: unit, label: "ma",
                       trend: today.map { $0 == average ? 0 : ($0 > average ? 1 : -1) } ?? 0, hot: true, upIsGood: true),
            ], hue: Self.hue)
        }
    }

    // MARK: - Előzmények

    @ViewBuilder private var elozmenyek: some View {
        let rows = Array(drillDays(.alvas, brief).reversed())       // today on top
        if rows.isEmpty {
            VKNote(icon: "calendar", title: "Még nincs mit sorba tennem",
                   line: "Néhány nap adat után itt sorakoznak a napjaid, a legfrissebb elöl.")
        } else {
            VKDayList(title: "A napok mögötte · mély alvás",
                      rows: rows.map { VKDayRow(id: "day-\($0.day)", day: $0.day, value: $0.value, fill: $0.fill, today: $0.today) },
                      hue: Self.hue)
        }
        VKAskRow("Kérdezd meg Boopot a hosszú távú alvásodról") { openDestination(.chat) }
    }

    // MARK: - Ma este (the area's short path, the old „Mit tehetsz")

    @ViewBuilder private var tonight: some View {
        let steps = withReminder(PathBuilder.steps(for: .alvas, brief: brief, now: ctx.now, evening: ctx.evening),
                                 time: ctx.reminder.isOn ? ctx.reminder.time : nil)
        if !steps.isEmpty {
            VKSectionTitle("Mit tehetsz")
            VKTintCard(hue: Self.hue, padding: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(steps.enumerated()), id: \.element.id) { k, st in
                        VKTimelineRow(time: st.time, title: st.title, detail: st.sub, color: Self.hue, icon: vkSymbol(st.glyph),
                                      planned: !st.done, last: k == steps.count - 1)
                        stepCard(st)
                    }
                }
            }
        }
    }

    @ViewBuilder private func stepCard(_ st: PathStep) -> some View {
        switch st.id {
        case "sleep-night":
            if let s = brief.day.sleep, !roomShowsHypnogram(s) {
                Text("Az alvásszakaszaidat erről az éjszakáról nem látom.").font(.footnote).foregroundStyle(VK.ink2)
                    .padding(.leading, 118).padding(.trailing, 12).padding(.bottom, 12)
            }
        case "bedtime", "wind-down":
            VStack(alignment: .leading, spacing: 10) {
                if !brief.tonightTip.isEmpty {
                    Text(brief.tonightTip).font(.subheadline).foregroundStyle(VK.ink.opacity(0.88))
                        .fixedSize(horizontal: false, vertical: true)
                }
                if reminderTarget(brief) != nil {
                    if ctx.reminder.isOn, let time = ctx.reminder.time {
                        VKButton(reminderPillTitle(time), primary: false, action: ctx.toggleReminder)
                    } else {
                        VKButton("Emlékeztess", action: ctx.toggleReminder)
                    }
                }
            }
            .padding(.leading, 118).padding(.trailing, 12).padding(.bottom, 14)
        default:
            EmptyView()
        }
    }

    // MARK: - Words and numbers

    private var nightSub: String {
        guard let s = brief.day.sleep else { return maiCopy(brief, .alvas).sentence }
        let deep: String = s.deepMin.map { ", ebből \($0) perc mély" } ?? ""
        let bed: String = s.bedtime.map { ". \($0)-kor aludtál el" } ?? ""
        return "\(hoursMinutes(s.totalMin))\(deep)\(bed). \(maiCopy(brief, .alvas).sentence)"
    }

    private func deepTrend(_ deep: Int?, week: [Int?]) -> Int {
        guard let deep, let delta = deepDelta(deep: deep, week: week) else { return 0 }
        return delta == 0 ? 0 : (delta > 0 ? 1 : -1)
    }

    private var restingHr: Int? { brief.day.restingHrWeek.last ?? nil }
}
