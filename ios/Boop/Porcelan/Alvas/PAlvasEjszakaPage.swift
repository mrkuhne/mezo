import SwiftUI
import BoopCore
import BoopDesign

/// ATLAS · Porcelán — the sleep page behind Ma's sleep score (`mezo-r36n9.595`). Last night first, as steps through its
/// stages; then what Atlas makes of it and what happened before it; then the sleeps of the day, apart from
/// the nights; then the fortnight, the rhythm of going to bed, and the month's trends.
/// Everything but the two score pages' shared frame lives here: the score itself stands beside Atlas's words.
struct PAlvasEjszakaPage: View {
    let onBack: () -> Void
    /// Opens the chat with this question written in.
    let onChat: (String) -> Void

    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @Environment(NightStore.self) private var nights: NightStore?
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(\.openPick) private var openPick
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var info = false
    @State private var opened: Night?
    #if DEBUG
    @MainActor private static var stillShown = false
    #endif

    private var brief: Brief? { morning?.brief }
    private var day: String { brief?.date ?? evadToday(BoopClock.now(), calendar: .current) }
    private var page: NightPage? { nights?.page.flatMap { $0.date == day ? $0 : nil } }
    /// The nights' answer first; until it comes (or without it) the brief's own copy of last night.
    private var night: Night? { page?.night ?? brief?.day.sleep.map { Night($0, date: day) } }
    private var score: Int? { ScoreDetailContent(kind: .alvas, brief: brief, vitals: [:], vitalsUnavailable: true).ring.percent }

    private struct Reload: Equatable { let day: String, night: Brief.Sleep?, logged: Int }

    var body: some View {
        PCPage(tab: .ma, lean: .cool, shelfAfter: 14) {
            HStack(spacing: 8) {
                PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onBack)
                Spacer(minLength: 8)
                PCWordmark(compact: true)
                Spacer(minLength: 8)
                PCRoundButton("info", label: "Mit jelentenek a szakaszok és a pontszám?", size: 40) { info = true }
            }
            .frame(height: 48)
        } content: {
            head
            lead
            if missing { nightsMissing }
            evaluation
            if let night = page?.night, let before = page?.before { PAlvasElotteCard(before: before, night: night) }
            PAlvasNappalCard(sleeps: page?.daytime ?? [], today: day)
            history
        }
        // read again when the night changes under the page: one written by hand here, or a sync that corrected it or
        // brought another day's sleep (the page shows a fortnight)
        .task(id: Reload(day: day, night: brief?.day.sleep, logged: (ritmus?.days.stamp(day, only: [.sleep, .health, .texts]) ?? 0)
            + (ritmus?.days.stamp(anyDay: [.sleep]) ?? 0))) {
            #if DEBUG
            if UserDefaults.standard.bool(forKey: "pScoreInfo"), !Self.stillShown { Self.stillShown = true; info = true }
            #endif
            async let v: Void? = vitals?.load()
            await nights?.load(day: day)
            _ = await v
        }
        .sheet(isPresented: $info) { PScoreInfoSheet(kind: .alvas).pcSheetStyle() }
        .sheet(item: $opened) { PAlvasEjszakaSheet(night: $0).pcSheetStyle() }
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: - Last night

    /// The page's lead stands in the night landscape, without a card (owner, 2026-12-31, #349): how long he slept on the
    /// left, the figure on the right.
    private var head: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Alvás").font(PCFont.group).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity)
            HStack(alignment: .bottom, spacing: 6) {
                Group {
                    if let night { PAlvasLength(night: night, besideFigure: true) } else if !waitingForNight { says(unreachable ? "Most nem érem el az éjszakádat." : "Nem látom a tegnapi éjszakádat.") }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                PCHeadFigure("alvas", height: 190, maxWidth: 150, melts: true)
            }
            // the sleeper lies on the hills under the moon, however little there is to say beside
            .frame(minHeight: typeSize.isAccessibilitySize ? nil : 176)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 4)
        .pcLandscape(.night)
    }

    private var unreachable: Bool { brief == nil && page == nil }
    private var waitingForNight: Bool {
        unreachable && (nights?.loading == true || (morning?.problem == nil && nights?.failed != true))
    }

    @ViewBuilder private var lead: some View {
        if let night {
            PCTile(padding: PCCalm.padding, tint: .sleep, lead: true) {
                PAlvasNightView(night: night, pulse: page?.night == nil ? nil : nights?.pulse, saysLength: false)
            }
        } else if waitingForNight {
            PCBone(height: 360, radius: PC.tileRadius).accessibilityLabel("Betöltöm az éjszakádat")
        } else if unreachable {
            PCTile(padding: PCCalm.padding, tint: .sleep, lead: true) {
                PCQuietButton(title: "Újra") {
                    Task { async let m: Void? = morning?.load(date: BoopClock.now()); await nights?.load(day: day); _ = await m }
                }
            }
        } else {
            PCTile(padding: PCCalm.padding, tint: .sleep, lead: true) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Ha nem volt rajtad a gyűrű vagy az óra, magad is beírhatod, mettől meddig aludtál.")
                        .font(.body).foregroundStyle(PC.ink2).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                    PCQuietButton(title: "Beírom az alvásomat") { openPick(.quick(.sleep)) }
                    talk(nil)
                }
            }
        }
    }

    private func talk(_ about: Night?) -> some View {
        PCQuietButton(title: "Beszéljük meg", symbol: "bubble.left.and.text.bubble.right.fill") {
            onChat(PAlvasText.question(about, targetMin: brief?.regeneracio?.sleepTargetMin))
        }
    }

    /// Last night stands from the brief, but the other nights and the evening did not come.
    private var missing: Bool { nights?.failed == true && page == nil && night != nil }
    private var nightsMissing: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("A korábbi éjszakáidat és az estédet most nem érem el.")
                .font(.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            PCQuietButton(title: "Újra") { Task { await nights?.load(day: day) } }
        }
        .padding(.horizontal, 4)
    }

    private func says(_ text: String) -> some View {
        Text(text).font(PCFont.display(22, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
            .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
    }

    // MARK: - What Atlas makes of it

    /// The server's words; without them the brief's own sentence of the morning.
    private var review: NightReview? {
        if let r = page?.review { return r }
        guard let m = brief?.metric(.alvas), !m.sentence.isEmpty else { return nil }
        return NightReview(headline: PScoreText.readingTitle(m.headline) ?? "Így aludtál", paragraphs: [unparted(m.sentence)],
                           tonight: brief?.day.bedtimeTarget.map { "Feküdj le \($0)-kor." })
    }

    /// The words are being written and still asked for. After the last asking, or when it fails, what there is stays.
    private var beingWritten: Bool { page != nil && nights?.beingWritten == true }

    @ViewBuilder private var evaluation: some View {
        if let night, let review {
            // Words that would only be read and then taken away are not shown: the short rule words while Atlas's own
            // are written, and the brief's sentence while the first answer is on its way. The sign stands there.
            let unwritten = (beingWritten && !review.aiWords) || (page == nil && nights?.firstAnswerComing == true)
            PCTile(padding: PCCalm.padding) {
                VStack(alignment: .leading, spacing: 18) {
                    if unwritten {
                        if score != nil { evaluationHead(nil) }
                        PCWriting("Atlas írja az értékelésedet", hue: .sleep)
                    } else {
                        evaluationHead(review.headline)
                        // above the words, where reading starts: he learns they will change before they do
                        if beingWritten { PCWriting("Új adat érkezett, Atlas újraírja", shape: .line, hue: .sleep) }
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(Array(review.paragraphs.enumerated()), id: \.offset) { _, p in
                                Text(p).font(.body).foregroundStyle(PC.ink).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        if let tonight = review.tonight, !tonight.isEmpty { tonightPart(tonight) }
                    }
                    talk(night)
                }
            }
            .onChange(of: unwritten) { was, now in
                if was, !now { AccessibilityNotification.Announcement("Elkészült az értékelésed.").post() }
            }
        }
    }

    /// `headline` nil: the score alone, while the words are written.
    private func evaluationHead(_ headline: String?) -> some View {
        let line = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 16))
        return line {
            if let score {
                PCDial(value: Double(score), hue: .sleep, size: 68, valueText: "\(score)", accessibilityName: "Alváspontszám")
                    .accessibilityHidden(true)
            } else {
                PCAtlasMark(size: 40).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 3) {
                if score != nil {
                    // alone it is the head's one line: a long word that shrinks before it would break in two
                    Text("Alváspontszámod").font(headline == nil ? PCFont.group : PCCalm.state)
                        .foregroundStyle(headline == nil ? PC.ink : PCHue.sleep.text)
                        .lineLimit(headline == nil ? 1 : nil).minimumScaleFactor(headline == nil ? 0.5 : 1)
                }
                if let headline { Text(headline).font(PCFont.group).foregroundStyle(PC.ink) }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((score.map { "Alváspontszámod \($0) a százból. " } ?? "") + (headline ?? ""))
        .accessibilityAddTraits(.isHeader)
    }

    private func tonightPart(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            PCSymbol("moon.stars.fill", size: 18).foregroundStyle(PCHue.sleep.text).frame(width: 26, height: 26).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("Ma este").font(PCCalm.state).foregroundStyle(PCHue.sleep.text)
                Text(text).font(PCCalm.says).foregroundStyle(PC.ink).lineSpacing(3)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.top, 16)
        .overlay(alignment: .top) { Rectangle().fill(PC.hairline).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }

    // MARK: - The nights before

    @ViewBuilder private var history: some View {
        let list = page?.nights ?? []
        let fortnight = nightDays(list, endingOn: day, count: 14)
        let month = nightDays(list, endingOn: day, count: 30)
        if fortnight.filter({ $0.night != nil }).count >= 2 {
            PCCalmCard("Az utolsó 14 éjszaka", icon: "chart.bar.fill", hue: .sleep,
                       status: averageSleep(fortnight).map { "Átlagosan \(PAlvasText.length($0))" }, inset: true) {
                VStack(alignment: .leading, spacing: 16) {
                    PCNightStack(columns: PAlvasText.columns(fortnight), goal: brief?.regeneracio?.sleepTargetMin) { id in
                        opened = fortnight.first { $0.id == id }?.night
                    }
                    .pChartTextCap()
                    stageKey
                }
            }
            if let rhythm = NightRhythm(fortnight, target: brief?.day.bedtimeTarget) { rhythmCard(rhythm, fortnight) }
        }
        let trends = trendList(month)
        if !trends.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                PCGroupHead("Az elmúlt 30 éjszaka")
                PCCarousel(items: trends, pageWidthFraction: 0.8) { t in trendTile(t) }
            }
        }
    }

    /// Which violet is which, in the order of the bars.
    private var stageKey: some View {
        let line = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 18))
        return line {
            ForEach(1..<4, id: \.self) { i in
                HStack(spacing: 7) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous).fill(pcStageColor(i)).frame(width: 11, height: 11)
                    Text(PAlvasText.stageNames[i]).font(.system(.footnote, design: .rounded).weight(.medium)).foregroundStyle(PC.ink2)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func rhythmCard(_ r: NightRhythm, _ days: [NightDay]) -> some View {
        let target = brief?.day.bedtimeTarget
        return PCCalmCard("Mikor alszol", icon: "clock.fill", hue: .sleep, pressed: true, inset: true) {
            VStack(alignment: .leading, spacing: 16) {
                if let says = PAlvasText.rhythmStatus(r, target: target) {
                    Text(says).font(PCCalm.says).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
                PCNightSpans(bars: days.map { d in
                    guard let b = d.night?.bedtime.flatMap(NightRhythm.afterNoon), let span = d.night?.spanMin else { return nil }
                    return .init(from: r.fraction(b), to: r.fraction(b + span))
                }, labels: days.map { PAlvasText.dayLetter($0.date) },
                             marks: r.marks, goal: target.flatMap(NightRhythm.afterNoon).map(r.fraction))
                .pChartTextCap()
            }
        }
    }

    // MARK: - Trends

    private static let beats = "\u{a0}ütés percenként"

    private func trendList(_ month: [NightDay]) -> [PAlvasText.Trend] {
        var out = [
            PAlvasText.trend("deep", icon: "moon.zzz.fill", name: "Mély alvás", days: month, value: { PAlvasText.stage($0.deepMin, of: $0) }, says: PAlvasText.length),
            PAlvasText.trend("rem", icon: "sparkles", name: "REM alvás", days: month, value: { PAlvasText.stage($0.remMin, of: $0) }, says: PAlvasText.length),
            PAlvasText.trend("hr", icon: "waveform.path.ecg", name: "Éjszakai pulzus", days: month, value: \.sleepingHr, says: { "\($0)" }, unit: Self.beats),
        ].compactMap { $0 }
        // a ring's resting pulse is the night's own: one of the two is enough
        if let r = vitals?.readings[.restingHr], r.series.compactMap({ $0 }).count >= 5, !(r.name == "Éjszakai pulzus" && out.contains { $0.id == "hr" }) {
            let status: String? = switch r.status {
            case .inRange: "a szokásos sávodban van"
            case .better: "a szokásosnál jobb"
            case .worse: "eltér a szokásostól"
            default: nil
            }
            let today = r.today.map { "Ma \(VitalKind.restingHr.format($0))\(Self.beats)" + (status.map { ", \($0)." } ?? ".") }
            out.append(.init(id: "resting", icon: "heart.fill", name: r.name, state: today ?? "Ma még nincs mérés.", values: r.series))
        }
        return out
    }

    private func trendTile(_ t: PAlvasText.Trend) -> some View {
        PCWell(padding: 0, radius: PC.tileRadius) {
            VStack(alignment: .leading, spacing: 14) {
                PCCardHead(fallback: t.icon, hue: .sleep, name: t.name, status: t.state, stateColor: PC.ink2, end: .none)
                PCSpark(values: t.values, hue: .sleep).frame(height: 70)
            }
            .padding(16)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(t.spoken)
    }
}
