import SwiftUI
import BoopCore
import BoopDesign

/// ATLAS · Fényasztal (mezo-r36n9.434): **Ma** on the light table. The wiring is `MaPage`'s own (stores, loads, sheets,
/// pushed pages, the day picked from the calendar); this is only its second composition: the Atlas globe on the stage
/// with the three daily scores beside it, the doors to the rooms Ma owns, then the day as a wall of instruments.
/// Section order still comes from `maSections`.
extension MaPage {
    private var faDay: Date { pastDay ?? Date() }

    var faBody: some View {
        FAPage(page: "Ma", day: faDay, week: faWeek(of: faDay),
               onPick: { pick($0) },
               onWeek: { pick(faWeekStep(from: faDay, by: $0)) },
               onCalendar: { calendarOpen = true },
               onRefresh: {
                   // the same loads the page runs when it comes back to the front
                   if pastDay == nil { await morning?.load(date: Date()) } else { pick(pastDay) }
                   await loadFood(); await vitals?.load(); await testadatok?.loadCard(); await aHeted?.load()
               },
               controls: { EmptyView() }) { proxy in
            faStage(proxy)
            FADoors(doors: faDoors(proxy))
            VStack(spacing: FA.gap) {
                if pastDay != nil {
                    HStack {
                        Spacer(minLength: 0)
                        FAIconButton("arrow.uturn.backward", label: "Vissza a mai napra", lit: true) { pick(nil) }
                    }
                }
                if waiting { faPlaceholders.transition(.opacity) }
                ForEach(Array(sections.enumerated()), id: \.element) { i, s in
                    faSection(s).faArrive(i, shown: faArrived)
                }
                if brief == nil, !waiting, pastDay == nil, problemNote == nil { faEmpty(napEmptyState(link)) }
            }
            .padding(.horizontal, FA.margin)
        }
        .task { faArrived = true }
    }

    // MARK: - Stage: the day dial, the three scores and the next moment on leader lines

    /// "HH:mm" -> minute of the day.
    private func faMinute(_ t: String) -> Int? {
        let p = t.split(separator: ":")
        guard p.count >= 2, let h = Int(p[0]), let m = Int(p[1]) else { return nil }
        return h * 60 + m
    }

    private var faNowMinute: Int? {
        guard pastDay == nil else { return nil }
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    /// The day's moments the timeline shows (sleep is the dial's band, not a point), with their minute.
    private func faMoments(_ brief: Brief?) -> [(entry: TimelineEntry, minute: Int)] {
        guard let brief else { return [] }
        return dayTimeline(brief).compactMap { e in
            guard e.kind != .sleep, let m = faMinute(e.time) else { return nil }
            return (e, m)
        }
    }

    /// The next moment still ahead today (a planned one at or after the current minute).
    private func faNext(_ moments: [(entry: TimelineEntry, minute: Int)]) -> (entry: TimelineEntry, minute: Int)? {
        guard let now = faNowMinute else { return nil }
        return moments.filter { $0.entry.planned && $0.minute >= now }.min { $0.minute < $1.minute }
    }

    private var faShortDate: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "hu_HU")
        f.dateFormat = "MMM d."
        return f.string(from: faDay)
    }

    private func faStage(_ proxy: ScrollViewProxy) -> some View {
        let scores = Array(dailyScores(brief).prefix(3))
        let moments = faMoments(brief)
        let next = faNext(moments)
        let now = faNowMinute
        let past = pastDay != nil
        let sleep: (from: Int, to: Int)? = {
            guard let s = brief?.day.sleep, let b = s.bedtime.flatMap(faMinute), let w = s.wakeup.flatMap(faMinute) else { return nil }
            return (b, w)
        }()
        let rings = scores.map { r in
            FADialRing(r.percent.map { min(Double($0), 100) / 100 },
                       band: r.dialBand.map { ($0.lowerBound / 100)...($0.upperBound / 100) },
                       tone: r.over ? .warm : .normal)
        }
        let events = moments.map { FADialEvent($0.entry.id, minute: $0.minute, done: !$0.entry.planned) }
        let doneCount = moments.filter { !$0.entry.planned }.count

        let kicker: String, value: String, caption: String?
        if past { kicker = "Visszanézed"; value = faShortDate; caption = nil }
        else if let next { kicker = "Következő"; value = next.entry.time; caption = next.entry.title }
        else if !moments.isEmpty, doneCount == moments.count { kicker = "Ma"; value = "kész"; caption = nil }
        else {
            // nothing left on the plan: the dial's centre is simply the clock
            let m = now ?? 0
            kicker = "Most"; value = String(format: "%02d:%02d", m / 60, m % 60)
            caption = nil
        }

        func scoreCallout(_ i: Int, degrees: Double) -> FACallout? {
            guard scores.indices.contains(i) else { return nil }
            let ring = scores[i]
            let fraction = ring.percent.map { min(Double($0), 100) / 100 }
            // the goal is the bar's band and the verdict is the tone; only measured values and the honesty word stay
            let caption: String? = switch ring.kind {
            case .terheles: ring.percent == nil ? "Nincs adat" : nil
            case .regeneracio: ring.percent == nil ? "Nincs adat" : (ring.caption == "Becslés" ? "Becslés" : nil)
            case .alvas: ring.percent == nil ? "Nincs adat" : (ring.caption.isEmpty ? nil : ring.caption)
            }
            return FACallout("score-\(ring.kind.title)", title: ring.kind.title, value: ring.percent.map { "\($0)" },
                             caption: caption, tone: ring.over ? .warm : .normal, fraction: fraction,
                             band: ring.dialBand.map { ($0.lowerBound / 100)...($0.upperBound / 100) },
                             anchor: FADayDial.ringPoint(i, degrees: degrees),
                             hint: past ? nil : "Megnyitja a \(ring.kind.title) részleteit",
                             voice: ring.accessibility,
                             zoom: ShellPage.score(ring.kind),
                             action: past ? nil : { onScore(ring.kind) })
        }
        var right: [FACallout] = [scoreCallout(2, degrees: 65)].compactMap { $0 }
        if !past, brief != nil {
            let jump = { withAnimation(reduceMotion ? nil : FAMotion.nav) { proxy.scrollTo("bottom", anchor: .top) } }
            // the centre already names the next moment; the callout counts the day's moments instead
            if !moments.isEmpty {
                right.append(FACallout("next", title: "A nap", value: "\(doneCount)/\(moments.count)",
                                       fraction: Double(doneCount) / Double(moments.count),
                                       anchor: FADayDial.minutePoint(next?.minute ?? now ?? 1439),
                                       hint: "Az idővonalhoz görget",
                                       voice: "\(doneCount) pont kész \(moments.count)-ból", action: jump))
            }
        }
        return FAHoloStage(left: [scoreCallout(0, degrees: 295), scoreCallout(1, degrees: 245)].compactMap { $0 },
                           right: right, waiting: waiting) {
            FADayDial(now: now, events: events, sleep: sleep, rings: rings, kicker: kicker, value: value,
                      caption: caption, paused: scenePhase != .active)
        }
        .padding(.horizontal, FA.margin)
    }

    // MARK: - Doors: the rooms Ma owns

    private func faDoors(_ proxy: ScrollViewProxy) -> [FADoor] {
        var out: [FADoor] = []
        if SzokasokFeature.enabled, let szokasok, szokasok.snapshot != nil {
            let n = szokasok.chains.filter(\.isActive).count
            out.append(FADoor(id: "szokasok", title: "Szokások", icon: "checklist", value: n > 0 ? "\(n)" : nil,
                              image: "fa-tile-szokasok",
                              hint: "Megnyitja a Szokások szobát") { szokasokRoom = true })
        }
        if let state = rutinState {
            let value: String? = if case .active(let w, let n) = state { "\(w)/\(n)" } else { nil }
            let note: String? = switch state {
            case .active: nil
            case .planned: "hamarosan"
            case .halfDone: "félbehagyva"
            case .ended: "véget ért"
            case .none: "még nincs"
            }
            out.append(FADoor(id: "rutin", title: "Rutin", icon: "scope", value: value, note: note, image: "fa-tile-rutin",
                              hint: "Megnyitja a Rutint") {
                switch state {
                case .planned, .active: rutinZoom = "rutin-door"; rutinPage = true
                default: rutinLaunch = rutin?.startLaunch()
                }
            })
        }
        if szakertok?.rowAvailable == true {
            out.append(FADoor(id: "szakertok", title: "Szakértők", icon: "person.2",
                              image: "fa-tile-szakertok", hint: "Odaugrik a szakértők sorához") {
                withAnimation(reduceMotion ? nil : FAMotion.nav) { proxy.scrollTo("szakertok", anchor: .center) }
            })
        }
        if let aHeted {
            out.append(FADoor(id: "heted", title: "A heted", icon: "calendar.day.timeline.left",
                              note: aHeted.cardOpen ? "vár rád" : nil, image: "fa-tile-heted",
                              hint: "Megnyitja a heti összegzést", action: onHeted))
        }
        return out
    }

    // MARK: - The wall

    @ViewBuilder private func faSection(_ s: MaSection) -> some View {
        switch s {
        case .problem:
            if let note = problemNote {
                FAErrorRow(note) {
                    if let day = pastDay { pick(day) } else { Task { await morning?.load(date: Date()) } }
                }
            }
        case .boop:
            if let brief { faMessage(brief) }
        case .napCarousel:
            if let brief { faToday(brief) }
        case .tanulas:
            if let aHeted, aHeted.cardOpen { section(s) } else if let card = testadatok?.card { faTanulas(card) }
        case .rutinScene:
            if let o = evadStore?.overview { faRutin(o) }
        case .timeline:
            if let brief { faTimeline(brief) }
        case .rutinCard, .szakertok, .szokasok:
            // these keep their own card and its behaviour; the panel frame and the palette reach them through the kit
            section(s)
        }
    }

    /// Atlas's message: the day in two sentences, the way into the conversation, and yesterday's short review.
    private func faMessage(_ brief: Brief) -> some View {
        let head = maiCopy(brief, .forma).headline
        let text = brief.brief.map(\.text).joined(separator: " ")
        let time = maClock(brief.generatedAt)
        return FAPanel(style: .active) {
            VStack(alignment: .leading, spacing: 12) {
                FASignalHead("Atlas", time: time, trailing: pastDay == nil ? nil : faShortDate)
                FAMaMessageText(head: head, text: text.isEmpty ? "Még gyűjtöm." : text)
                HStack {
                    Spacer(minLength: 0)
                    FAIconButton("bubble.left", label: "Beszéljük meg") { onChat() }
                        .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
                }
                if let review = yesterdayReview {
                    Rectangle().fill(FA.lineSoft).frame(height: 1)
                    Button { yesterdayOpen = review } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "clock.arrow.circlepath").font(.system(size: 17, weight: .light))
                                .foregroundStyle(FA.light).frame(width: 24).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Atlas a tegnapodról").font(FAFont.title).foregroundStyle(FA.ink)
                                Text(review.preview).font(FAFont.caption).foregroundStyle(FA.ink2).lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(FA.light).accessibilityHidden(true)
                        }
                        .frame(minHeight: 44).contentShape(.rect)
                    }
                    .buttonStyle(FAPressStyle())
                    .accessibilityHint("Megnyitja Atlas rövid értékelését a tegnapi napról")
                }
            }
        }
        .id("scene")
    }

    /// „A mai napod": food and movement side by side, the health watch under them (today only).
    private func faToday(_ brief: Brief) -> some View {
        VStack(spacing: FA.gap) {
            FAPair {
                Button { FAHaptics.tap(); onRoom(RoomEntry(.fuel)) } label: {
                    FAMaFoodPanel(day: brief.day, points: pastDay == nil ? kaja?.score : nil)
                }
                .buttonStyle(FAPressStyle())
                .accessibilityHint("Megnyitja az Étel oldalt")
            } right: {
                Button { FAHaptics.tap(); onTab(.edzes) } label: {
                    FAMaMovePanel(day: brief.day, today: pastDay == nil)
                }
                .buttonStyle(FAPressStyle())
                .accessibilityHint("Megnyitja az Edzés oldalt")
            }
            if pastDay == nil {
                Button { FAHaptics.tap(); onTab(.test) } label: { FAMaHealthPanel(vitals: vitals) }
                    .buttonStyle(FAPressStyle())
                    .accessibilityHint("Megnyitja a Test oldalt")
            }
        }
        .id("mid")
    }

    /// The weekly learning card: what the system learned about the daily base, the week's usable days, old → new.
    private func faTanulas(_ card: TDWeeklyCard) -> some View {
        FAPanel("Heti tanulás", icon: "graduationcap", trailing: tdWeekRange(card.weekStart), arrow: true, style: .active) {
            VStack(alignment: .leading, spacing: 12) {
                Button(action: onHeti) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .center, spacing: 14) {
                            FAReadout(tdSigned(card.stepKcal), unit: "kcal", size: 40)
                            Spacer(minLength: 4)
                            VStack(alignment: .trailing, spacing: 5) {
                                FADots(total: 7, lit: card.usableDays, size: 8)
                                Text("\(card.usableDays)/7").font(FAFont.num(15, .regular, relativeTo: .callout))
                                    .monospacedDigit().foregroundStyle(FA.ink2)
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(card.usableDays) jó nap a hétből")
                        }
                        Text(tdCardHeadline(card)).font(FAFont.headline).foregroundStyle(FA.ink)
                            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 8) {
                            Text(tdKcal(card.appliedBaseKcal - card.stepKcal)).strikethrough().foregroundStyle(FA.ink3)
                            Image(systemName: "arrow.right").foregroundStyle(FA.light).accessibilityLabel("helyett")
                            Text("\(tdKcal(card.appliedBaseKcal)) kcal").foregroundStyle(FA.ink)
                        }
                        .font(FAFont.num(17, .regular, relativeTo: .body)).monospacedDigit()
                        if let line = tdSuspiciousLine(card) {
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "questionmark.circle").foregroundStyle(FA.warm).accessibilityHidden(true)
                                Text(line).font(FAFont.body).foregroundStyle(FA.ink2).multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                }
                .buttonStyle(FAPressStyle())
                .accessibilityElement(children: .combine)
                .accessibilityHint("Megnyitja a heti tanulást")
                HStack(spacing: 8) {
                    Spacer(minLength: 0)
                    FAIconButton("xmark", label: "Rendben") { Task { await testadatok?.dismissCard() } }
                        .accessibilityHint("Elrejti a kártyát")
                    FAIconButton("chevron.right", label: "Megnézem", lit: true, action: onHeti)
                }
            }
        }
        .vkZoomSource(ShellPage.testadatok(.het))
        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.97)))
    }

    /// The Rutin as an instrument: which week of how many, the weight curve with its projection, the three facts.
    private func faRutin(_ o: EvadOverview) -> some View {
        let h = o.head, p = o.pillars, wt = o.weight
        let pts = (wt.series + wt.projection).map(\.kg)
        return Button { rutinZoom = "rutin-scene"; rutinPage = true } label: {
            FAPanel("Rutin", icon: "scope", trailing: "\(h.week)/\(h.weeks)", arrow: true) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(h.title).font(FAFont.headline).foregroundStyle(FA.ink).multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    FAProgress(Double(h.week) / Double(max(h.weeks, 1)), height: 5)
                        .accessibilityLabel("\(h.week). hét a \(h.weeks)-ből")
                    if pts.count > 1 {
                        HStack(alignment: .center, spacing: 14) {
                            VStack(alignment: .leading, spacing: 2) {
                                FAReadout(wt.trendKg.map(faKg) ?? "–", unit: "kg", size: 30)
                                if let t = wt.targetKg {
                                    Label("\(faKg(t)) kg", systemImage: "arrow.right").labelStyle(.titleAndIcon)
                                        .font(FAFont.caption).foregroundStyle(FA.ink2)
                                }
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("Súlytrend \(wt.trendKg.map(faKg) ?? "nincs adat") kilogramm\(wt.targetKg.map { ", cél \(faKg($0))" } ?? "")")
                            FASpark(pts, dashedFrom: wt.projection.isEmpty ? nil : max(wt.series.count - 1, 0))
                                .frame(height: 54).accessibilityHidden(true)
                        }
                    }
                    HStack(alignment: .top, spacing: 8) {
                        FAStat("Edzésnapon", p.food.trainDayKcal.map { maThousands($0) } ?? "–", unit: "kcal")
                        FAStat(p.sleep.bedtime.map { "Alvás · \($0)" } ?? "Alvás",
                               p.sleep.needMin.map { "\($0 / 60) ó \($0 % 60) p" } ?? "–")
                        FAStat("Edzés a héten", "\(p.block.gymDays.count)×")
                    }
                }
            }
        }
        .buttonStyle(FAPressStyle())
        .accessibilityHint("Megnyitja a Rutint")
        .vkZoomSource("rutin-scene")
        .id("rutin")
    }

    /// The day in clock order on the light track: what happened lit, the present one pulsing, what is ahead hollow.
    private func faTimeline(_ brief: Brief) -> some View {
        let entries = dayTimeline(brief)
        let sleepScore = dailyScores(brief).first { $0.kind == .alvas }?.percent.map { min($0, 100) }
        let nowMin = faNowMinute
        let upcoming = faNext(faMoments(brief))?.entry.id
        let items: [FATrackItem] = entries.map { e in
            let minute = faMinute(e.time)
            let state: FATrackState
            // "planned" only means not logged yet — the old page never called it missed, so neither does the track
            if !e.planned { state = .done }
            else if pastDay == nil, e.id == upcoming { state = (minute.map { $0 - (nowMin ?? 0) } ?? 99) <= 15 ? .now : .next }
            else { state = .next }
            // a meal's energy and protein are already in its detail; the night's score is added
            let extra = e.kind == .meal ? [] : faTimelineChips(e, brief: brief, sleepScore: sleepScore)
            let detail = ([faTrackDetail(e)].filter { !$0.isEmpty } + extra).joined(separator: " · ")
            return FATrackItem(e.id, time: e.time, title: e.title, detail: detail.isEmpty ? nil : detail, state: state)
        }
        return FAPanel("Idővonal", icon: "clock", trailing: nil) {
            if entries.isEmpty {
                Text("Még üres").font(FAFont.body).foregroundStyle(FA.ink2)
            } else {
                FALightTrack(items)
            }
        }
        .id("bottom")
    }

    /// A row's sub-line cut to its numbers: the track's state already says done / still ahead.
    private func faTrackDetail(_ e: TimelineEntry) -> String {
        switch e.kind {
        case .bedtime: return ""
        case .checkin: return e.planned ? "" : e.detail
        case .sleep: return e.detail.replacingOccurrences(of: "ébredés ", with: "")
        case .meal: return e.detail  // "22 g" alone would not say which macro; the track takes no colour
        default: return e.detail.replacingOccurrences(of: " · megvolt", with: "").replacingOccurrences(of: "megvolt", with: "")
        }
    }

    /// The night's score: the same fact the other look puts on the row.
    private func faTimelineChips(_ e: TimelineEntry, brief: Brief, sleepScore: Int?) -> [String] {
        e.kind == .sleep ? (sleepScore.map { ["\($0) pont"] } ?? []) : []
    }

    // MARK: - States

    private var faPlaceholders: some View {
        VStack(spacing: FA.gap) {
            FASkeletonPanel("Atlas üzenete", icon: "sparkle", lines: 4)
            FAPair { FASkeletonPanel("Étel", icon: "fork.knife", lines: 3) } right: { FASkeletonPanel("Mozgás", icon: "figure.run", lines: 3) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A nap betöltése folyamatban")
    }

    /// No brief yet (not connected, first sync, learning, no calendar): the same states and actions, in a panel.
    private func faEmpty(_ state: NapEmptyState) -> some View {
        let copy = napCopy(state)
        return FAPanel {
            FAEmpty(icon: "waveform.path.ecg", title: copy.title, sentence: copy.sentence, action: copy.action) {
                switch state {
                case .notConnected: connecting = true
                case .offline, .syncFailed: Task { await link?.syncNow() }
                default: break
                }
            }
        }
    }
}

/// „82,4"
func faKg(_ v: Double) -> String { String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") }

// MARK: - Panels

/// Étel ma: the day's energy on the dial, the three macros as levels under it.
private struct FAMaFoodPanel: View {
    let day: Brief.Day
    let points: Int?

    var body: some View {
        let d = day
        FAPanel("Étel", icon: "fork.knife", trailing: points.map { "\($0) pont" }, arrow: true) {
            VStack(spacing: 10) {
                FAGauge(value: Double(d.kcalSoFar) / max(Double(d.kcalTarget), 1), lineWidth: 5) {
                    VStack(spacing: -2) {
                        Text(maThousands(d.kcalSoFar)).font(FAFont.num(25, .light, relativeTo: .title)).monospacedDigit()
                            .foregroundStyle(FA.ink).lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText())
                        Text("/ \(maThousands(d.kcalTarget))").font(FAFont.caption).foregroundStyle(FA.ink2).lineLimit(1)
                        Text("kcal").faMicro(FA.light)
                    }
                    .padding(.horizontal, 16)
                }
                .frame(maxWidth: 124)
                VStack(spacing: 7) {
                    level("Fehérje", d.proteinG, Double(d.proteinG) / max(Double(d.proteinTarget), 1), FA.protein)
                    level("Szénhidrát", d.carbsG, Double(d.carbsG) / max(Double(d.kcalTarget) * 0.5 / 4, 1), FA.carbs)
                    level("Zsír", d.fatG, Double(d.fatG) / max(Double(d.kcalTarget) * 0.3 / 9, 1), FA.fat)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Étel: \(d.kcalSoFar) a \(d.kcalTarget) kilokalóriából. Fehérje \(d.proteinG) gramm, szénhidrát \(d.carbsG) gramm, zsír \(d.fatG) gramm\(points.map { ". \($0) pont" } ?? "")")
        .accessibilityAddTraits(.isButton)
    }

    private func level(_ name: String, _ grams: Int, _ fraction: Double, _ color: Color) -> some View {
        VStack(spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Circle().fill(color).frame(width: 7, height: 7).accessibilityHidden(true)
                Spacer(minLength: 2)
                Text("\(grams) g").font(FAFont.num(13, .regular, relativeTo: .footnote)).monospacedDigit().foregroundStyle(FA.ink)
            }
            FAProgress(fraction, color: color)
        }
    }
}

/// Mozgás ma: the session (or the first sport, or the rest day), its state, and the steps as a level.
private struct FAMaMovePanel: View {
    let day: Brief.Day
    let today: Bool

    var body: some View {
        let it = maSportItem(day)
        FAPanel("Mozgás", icon: it?.gym == false ? "figure.run" : "dumbbell", trailing: it?.time, arrow: true) {
            VStack(alignment: .leading, spacing: 9) {
                Text(it?.title ?? "Ma pihenőnap").font(FAFont.headline).foregroundStyle(FA.ink)
                    .multilineTextAlignment(.leading).lineLimit(3).minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
                if let it, !it.detail.isEmpty {
                    Text(it.detail).font(FAFont.caption).foregroundStyle(FA.ink2).multilineTextAlignment(.leading)
                }
                if let it, it.done {
                    FAChip("Kész", icon: "checkmark", tone: .ok)
                } else if it != nil, today {
                    FAChip("Indítás", icon: "play.fill", filled: true)
                }
                Spacer(minLength: 0)
                if let steps = day.steps {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Image(systemName: "figure.walk").font(.system(size: 13, weight: .light)).foregroundStyle(FA.light)
                                .accessibilityHidden(true)
                            Text(maThousands(steps)).font(FAFont.num(19, .regular, relativeTo: .title3)).monospacedDigit()
                                .foregroundStyle(FA.ink).contentTransition(.numericText())
                            Text("/ \(maThousands(day.stepsGoal))").font(FAFont.caption).foregroundStyle(FA.ink2).lineLimit(1)
                        }
                        FAProgress(Double(steps) / Double(max(day.stepsGoal, 1)), height: 5)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(it))
        .accessibilityAddTraits(.isButton)
    }

    private func spoken(_ it: MaSportItem?) -> String {
        var parts = ["Mozgás"]
        if let it { parts.append("\(it.title)\(it.time.map { ", \($0)" } ?? "")\(it.detail.isEmpty ? "" : ", \(it.detail)")\(it.done ? ", kész" : "")") }
        else { parts.append("ma pihenőnap") }
        if let steps = day.steps { parts.append("\(steps) lépés a \(day.stepsGoal)-ből") }
        return parts.joined(separator: ". ")
    }
}

/// Egészségfigyelő: how many of the measured values sit in the reader's own usual band, and which ones do not.
/// The same summary and the same gap states as the other look's card.
private struct FAMaHealthPanel: View {
    let vitals: VitalsStore?
    @Environment(SulyStore.self) private var suly: SulyStore?
    @Environment(MorningStore.self) private var morning: MorningStore?

    var body: some View {
        let today = vitals?.today.isEmpty == false ? vitals!.today : testDay(Date())
        let summary = maHealthSummary(bodyInputs(vitals: vitals, suly: suly?.snapshot, brief: morning?.brief, today: today),
                                      load: testLoad(vitals))
        let gap = MaHealthGap(vitals)
        let headline = summary.map { bodySummaryText($0).headline } ?? gap.headline
        let sub = summary.map(maHealthSub) ?? gap.sub
        let waiting = if summary == nil, case .loading = gap { true } else { false }
        FAPanel("Egészségfigyelő", icon: "shield.lefthalf.filled", arrow: true) {
            HStack(alignment: .center, spacing: 14) {
                FARing(value: summary.map { Double($0.normal) / Double(max($0.checked, 1)) },
                       tone: summary == nil ? .nodata : summary!.off.isEmpty ? .ok : .warm) {
                    if let summary {
                        VStack(spacing: -2) {
                            Text("\(summary.normal)/\(summary.checked)").font(FAFont.num(21, .regular, relativeTo: .title3))
                                .monospacedDigit().foregroundStyle(FA.ink).contentTransition(.numericText())
                        }
                    } else {
                        Image(systemName: "shield").font(.system(size: 24, weight: .ultraLight)).foregroundStyle(FA.ink3)
                    }
                }
                .frame(width: 84, height: 84)
                VStack(alignment: .leading, spacing: 6) {
                    if waiting {
                        FABone(170, height: 16); FABone(210)
                    } else {
                        Text(headline).font(FAFont.headline).foregroundStyle(FA.ink).multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        if let summary, !summary.off.isEmpty {
                            ForEach(Array(summary.off.prefix(3).enumerated()), id: \.offset) { _, flag in
                                FACheckRow(flag.item.name, mark: .warn, trailing: flag.direction == .higher ? "magasabb" : "alacsonyabb")
                            }
                        }
                        Text(sub).font(FAFont.caption).foregroundStyle(FA.ink2).multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Egészségfigyelő: \(headline). \(sub)")
        .accessibilityAddTraits(.isButton)
        // the scale's values count too: read the Súly snapshot once, after the page has settled (never at launch itself)
        .task(id: suly != nil) {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            await suly?.load()
        }
    }
}

/// Atlas's message: the headline and the body collapsed to three lines; a tap opens it all (VoiceOver always reads it all).
private struct FAMaMessageText: View {
    let head: String
    let text: String
    @State private var open = false
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !head.isEmpty {
                Text(head).font(FAFont.display).foregroundStyle(FA.ink).fixedSize(horizontal: false, vertical: true)
            }
            Text(text).font(FAFont.body).foregroundStyle(FA.ink2).lineSpacing(2)
                .lineLimit(open ? nil : 3).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
        .onTapGesture { withAnimation(.easeOut(duration: 0.2)) { open.toggle() } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([head, text].filter { !$0.isEmpty }.joined(separator: ". "))
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(open ? "Összecsukja" : "Kinyitja a teljes üzenetet")
    }
}
