import SwiftUI
import BoopCore
import BoopDesign

// The Sport page's Hét, Napló and Test in Porcelán (row 23, `mezo-r36n9.421.21`): the same data, words and doors as
// `SportHet`, `SportNaplo` and `SportTest`. Each inner page leads with one rose well (its one coloured card).

// MARK: - Hét

/// Sport → Hét: the week's numbers and two lanes a day, the six-week load, then the weekly rhythm — the recurring
/// slots, the one-off events and the kinds he can enter.
struct PSportHet: View {
    let week: SportOverview
    let schedule: SportScheduleStore
    let open: (SportHetSheet) -> Void
    let restore: () -> Void

    var body: some View {
        lead
        PCAtlasNote(text: PSportText.atlas(sportWeekHead(week).sentence))
        VStack(alignment: .leading, spacing: 14) {
            PCCalmCard("Terhelés · 6 hét", icon: "bolt.fill", hue: .load, status: "megterhelés × perc", quiet: true, pressed: true, inset: true) { loadChart }
        }
        VStack(alignment: .leading, spacing: 16) {
            PCGroupHead("A heti rend",
                        line: "Itt állítod, mikor sportolsz. A kondi napjait a Rutinban, a sportot itt — a kettő együtt adja a hetet.")
            slots
            events
            kinds
        }
    }

    // MARK: The week

    private var lead: some View {
        PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: .load, lead: true) {
            VStack(alignment: .leading, spacing: 16) {
                Text(sportWeekHead(week).headline).font(PCFont.tile).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                PSportFigures(figures: sportWeekFigures(week))
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(sportLanes(week)) { d in
                        VStack(spacing: 5) {
                            lane(d.gymShare, gym: true, done: d.gymDone)
                            lane(d.sportShare, gym: false, done: d.sportDone)
                            Text(d.name).font(.caption.weight(d.today ? .bold : .regular))
                                .foregroundStyle(d.today ? PCHue.load.text : PC.ink2)
                                .lineLimit(1).minimumScaleFactor(0.5)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(d.label)
                    }
                }
                .frame(minHeight: 130)
                NKFlowRow(spacing: 16) {
                    key(Circle().fill(PSport.gym.strong), "kondi")
                    key(Circle().fill(PSport.sport.strong), "sport")
                    key(RoundedRectangle(cornerRadius: 2).stroke(PC.ink2, lineWidth: 1), "tervben")
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Jelmagyarázat: kitöltött sáv kész, körvonalas tervben; felül kondi, alul sport.")
            }
        }
    }

    private func lane(_ share: Double, gym: Bool, done: Bool) -> some View {
        let c = PSport.layer(gym: gym).strong
        return ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 6).fill(PC.ink3.opacity(0.14)).frame(height: 52)
            if share > 0 {
                RoundedRectangle(cornerRadius: 6).fill(done ? c : c.opacity(0.18))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(c, lineWidth: done ? 0 : 1.2))
                    .frame(height: max(8, CGFloat(share) * 52))
            }
        }
    }

    private func key<S: View>(_ swatch: S, _ text: String) -> some View {
        HStack(spacing: 6) {
            swatch.frame(width: 9, height: 8)
            Text(text).font(PCFont.footnote).foregroundStyle(PC.ink2)
        }
    }

    // MARK: Terhelés · 6 hét

    @ViewBuilder private var loadChart: some View {
        if let load = schedule.weeksLoad, !load.weeks.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(sportLoadBars(load)) { w in
                        VStack(spacing: 4) {
                            VStack(spacing: 2) {
                                if w.sport > 0 { RoundedRectangle(cornerRadius: 4).fill(PSport.sport.strong).frame(height: max(3, CGFloat(w.sportShare) * 110)) }
                                if w.gym > 0 { RoundedRectangle(cornerRadius: 4).fill(PSport.gym.strong).frame(height: max(3, CGFloat(w.gymShare) * 110)) }
                            }
                            .frame(height: 114, alignment: .bottom)
                            Text(w.label).font(.caption2.weight(w.current ? .bold : .regular))
                                .foregroundStyle(w.current ? PC.ink : PC.ink3).lineLimit(1).minimumScaleFactor(0.5)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(sportLoadSummary(load))
                if let note = sportLoadUnknownNote(load) {
                    Text(note).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                }
            }
        } else if schedule.weeksLoad != nil {
            PSportQuiet("Még nincs terhelési adat — az első rögzített alkalom után itt lesz.")
        } else if schedule.problem != nil || schedule.offline {
            PSportQuiet(schedule.offline ? "Nincs net — a terhelést később mutatom." : "A terhelést most nem érem el.")
        } else {
            VStack(alignment: .leading, spacing: 8) { PCBone(height: 100, radius: 12) }
                .accessibilityLabel("Betöltés")
        }
    }

    // MARK: Rendszeres alkalmak

    private var slots: some View {
        VStack(alignment: .leading, spacing: 10) {
            PSportSubhead(title: "Rendszeres alkalmak", count: schedule.slots?.count) {
                PCRoundButton("plus", label: "Új rendszeres alkalom", size: 40) { open(.newSlot) }
                    .disabled(schedule.slots == nil).opacity(schedule.slots == nil ? 0.45 : 1)
            }
            if let slots = schedule.slots {
                if slots.isEmpty {
                    PCWell(padding: 16) { PSportQuiet("Még nincs rendszeres alkalmad. Vedd fel, mikor sportolsz, és mellé teszem a kondit.") }
                } else {
                    PCTray {
                        ForEach(Array(slots.enumerated()), id: \.element.listID) { k, sl in
                            if k > 0 { PCRule(inset: 56) }
                            Button { open(.slot(sl)) } label: {
                                PCShelfRow(symbol: kindSymbol(sl.sportKind), hue: PSport.sport, title: sportSlotTitle(sl),
                                           line: sportSlotLine(sl), opens: true)
                            }
                            .buttonStyle(PCPress())
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(sportSlotTitle(sl)), \(sportSlotLine(sl))")
                            .accessibilityHint("Megnyitja a szerkesztést")
                            .accessibilityAddTraits(.isButton)
                        }
                    }
                }
            } else if schedule.problem != nil {
                PCWell(padding: 16) {
                    PSportQuiet(schedule.problem == .offline ? "Nincs net, és még nincs elmentett heti rended." : "A heti rendedet most nem érem el.")
                }
            } else {
                PCWell(padding: 16) { PCBone(height: 40, radius: 12) }.accessibilityLabel("Betöltés")
            }
            if let gone = schedule.removed {
                HStack(spacing: 10) {
                    Text("Kitöröltem: \(sportSlotTitle(gone))").font(PCFont.footnote).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    PCSecondaryButton("Visszavonás", symbol: "arrow.uturn.backward", action: restore)
                }
                .padding(.horizontal, 4)
            }
        }
    }

    // MARK: Egyszeri események

    private var events: some View {
        VStack(alignment: .leading, spacing: 10) {
            PSportSubhead(title: "Egyszeri események", count: schedule.events?.count) {
                PCRoundButton("plus", label: "Új esemény", size: 40) { open(.newEvent) }
            }
            if let events = schedule.events {
                if events.isEmpty {
                    PCWell(padding: 16) { PSportQuiet("Nincs előtted egyszeri esemény. Ide jön például egy torna vagy egy hétvégi túra.") }
                } else {
                    PCTray {
                        ForEach(Array(events.enumerated()), id: \.element.id) { k, e in
                            if k > 0 { PCRule(inset: 82) }
                            Button { open(.event(e)) } label: { eventRow(e) }
                                .buttonStyle(PCPress())
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel("\(sportEventDateLabel(e.date)) \(sportEventTitle(e)), \(sportEventLine(e))")
                                .accessibilityHint("Megnyitja, itt törölheted")
                                .accessibilityAddTraits(.isButton)
                        }
                    }
                }
            } else if schedule.problem != nil {
                PCWell(padding: 16) { PSportQuiet("Az eseményeidet most nem érem el.") }
            } else {
                PCWell(padding: 16) { PCBone(height: 40, radius: 12) }.accessibilityLabel("Betöltés")
            }
        }
    }

    private func eventRow(_ e: SportEvent) -> some View {
        let tile = sportEventTile(e.date)
        return HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Text(vkSentence(tile.month)).font(PCFont.label).foregroundStyle(PCHue.load.text)
                Text(tile.day).font(PCFont.number(22, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
            .frame(width: 54, height: 56)
            .background { PCPressed(radius: 16) }
            VStack(alignment: .leading, spacing: 2) {
                Text(sportEventTitle(e)).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                Text(sportEventLine(e)).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                Text(sportEventEffect).font(PCFont.footnote).foregroundStyle(PCHue.load.text).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).padding(.top, 4)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .contentShape(Rectangle())
    }

    // MARK: Milyen sportot írhatsz be

    private var kinds: some View {
        let used = Set((schedule.slots ?? []).map(\.sportKind))
        return VStack(alignment: .leading, spacing: 10) {
            PSportSubhead(title: "Milyen sportot írhatsz be") { EmptyView() }
            PCWell(padding: 14) {
                NKFlowRow {
                    ForEach(SportKind.chips, id: \.self) { k in
                        PCStatusPill(k == .other ? "Egyéb" : k.name, hue: used.contains(k) ? PSport.sport : .neutral)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Beírható sportok: " + SportKind.chips.map { $0 == .other ? "egyéb" : $0.name.lowercased() }.joined(separator: ", "))
        }
    }

    private func kindSymbol(_ k: SportKind) -> String {
        switch k {
        case .volleyball: "volleyball.fill"
        case .running, .hike: "figure.run"
        default: "sportscourt.fill"
        }
    }
}

// MARK: - Napló

/// Sport → Napló: the last four weeks in the lead (sessions, effort, shoulder, the effort line) and every session as
/// a row that opens its correction; a log still on the phone says so and cannot be corrected yet.
struct PSportNaplo: View {
    let sessions: [SportSessionRecord]
    let pending: [SportSessionPayload]
    let today: String
    let offline: Bool
    let ageText: String?
    let edit: (SportSessionRecord) -> Void
    let log: () -> Void

    private var waiting: [SportSessionPayload] {
        pending.filter { p in !sessions.contains { $0.date == p.date && $0.time == p.time && $0.kind == SportKind(wire: p.sport) } }
    }

    var body: some View {
        if offline {
            PSportOffline(text: "Nincs net — a legutóbb látott naplót mutatom. Javítani és törölni kapcsolattal tudsz.", age: ageText)
        }
        if sessions.isEmpty && waiting.isEmpty {
            PCWell(padding: PC.tilePadding, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Még nincs rögzített sportod").font(PCFont.tile).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Egy edzés vagy meccs után rögzítsd — itt látod majd az alkalmaidat, a megterhelést és azt, hogy bírta a vállad.")
                        .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
            PCPrimaryButton("Sport rögzítése", symbol: "plus", action: log)
        } else {
            PCAtlasNote(text: sportJournalHead(sessions, today: today).sentence)
            if !sessions.isEmpty { lead(sportJournalHero(sessions, today: today)) }
            PCTray {
                ForEach(Array(waiting.enumerated()), id: \.offset) { i, p in
                    if i > 0 { PCRule(inset: 18) }
                    waitingRow(p)
                }
                ForEach(Array(sessions.enumerated()), id: \.element.id) { i, s in
                    if i > 0 || !waiting.isEmpty { PCRule(inset: 18) }
                    let c = sportJournalCard(s)
                    Button { edit(s) } label: { row(c) }
                        .buttonStyle(PCPress())
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(c.accessibility)
                        .accessibilityHint("Javítás vagy törlés")
                        .accessibilityAddTraits(.isButton)
                }
            }
        }
    }

    private func lead(_ h: SportJournalHero) -> some View {
        PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: .load, lead: true) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Az elmúlt 4 hét").font(PCFont.label).foregroundStyle(PCHue.load.text)
                PSportFigures(figures: h.figures)
                if h.rpeLine.count >= 2 {
                    PCSpark(values: h.rpeLine.map(Optional.some), hue: PSport.sport)
                        .frame(height: 54)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(h.lineLabel ?? "A megterhelés íve")
                }
                if let s = h.sentence {
                    Text(s).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func row(_ c: SportJournalCard) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(vkSentence(c.eyebrow)).font(PCFont.footnote).foregroundStyle(PC.ink3)
                Text(c.title).font(PCFont.tile).foregroundStyle(PC.ink)
                let facts = (c.chips + [c.kcalLine].compactMap { $0 }).joined(separator: " · ")
                if !facts.isEmpty {
                    Text(facts).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
                if let n = c.note {
                    Text(n).font(PCFont.body).italic().foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            if let load = c.load {
                VStack(alignment: .trailing, spacing: 0) {
                    Text("\(load)").font(PCFont.number(26, .semibold, relativeTo: .title2)).foregroundStyle(PCHue.load.text)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text("terhelés").font(.caption).foregroundStyle(PC.ink3)
                }
            }
            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).padding(.top, 4)
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .contentShape(Rectangle())
    }

    private func waitingRow(_ p: SportSessionPayload) -> some View {
        let kind = SportKind(wire: p.sport)
        let eyebrow = ([sportMonthDay(p.date), p.time].compactMap { $0 }).joined(separator: " · ")
        return HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(vkSentence(eyebrow)).font(PCFont.footnote).foregroundStyle(PC.ink3)
                Text(kind.name).font(PCFont.tile).foregroundStyle(PC.ink)
                HStack(alignment: .top, spacing: 6) {
                    PCSymbol("clock").font(.footnote).foregroundStyle(PC.ink3).accessibilityHidden(true)
                    Text("A telefonon vár — ha lesz net, elküldöm, utána javíthatod.").font(PCFont.footnote)
                        .foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .opacity(0.8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(kind.name), \(eyebrow.lowercased()), a telefonon vár, még nem ment el")
    }
}

// MARK: - Test

/// Sport → Test: how the gym and the sport load the body together this week (the map switched Együtt · Kondi · the
/// sport), the shoulder after sport over six weeks against the line at 7, the rest between the two, and the hints
/// with their „miért?".
struct PSportTest: View {
    let body_: SportBodyWeek?
    let shoulder: SportShoulder?
    let gaps: SportGaps?
    let week: SportOverview?
    let offline: Bool
    /// The one-sentence lead above the map; the page behind the Edzés tab goes without it.
    let head: Bool
    let why: (SportWhy) -> Void
    @State private var mode: SportMapMode
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(body: SportBodyWeek?, shoulder: SportShoulder?, gaps: SportGaps?, week: SportOverview?, offline: Bool,
         head: Bool = true, why: @escaping (SportWhy) -> Void) {
        self.body_ = body; self.shoulder = shoulder; self.gaps = gaps; self.week = week; self.offline = offline; self.why = why; self.head = head
        var start = SportMapMode.together
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "sportMap") {
        case "Kondi": start = .gym
        case "Röpi", "Sport": start = .sport
        default: break
        }
        #endif
        _mode = State(initialValue: start)
    }

    private var sportName: String { sportMapSportName(week) }

    var body: some View {
        if offline {
            PSportOffline(text: "Nincs net — a legutóbb látott képet mutatom.")
        }
        if let b = body_ {
            if head { PCAtlasNote(text: sportTestHead(b).sentence) }
            map(b)
        }
        if let s = shoulder {
            VStack(alignment: .leading, spacing: 14) {
                PCCalmCard("A vállad · 6 hét", icon: "figure.stand", hue: .load, status: "sport után, 1–10", quiet: true, pressed: true, inset: true) { shoulderChart(s) }
            }
        }
        if let g = gaps {
            VStack(alignment: .leading, spacing: 14) {
                PCCalmCard("Pihenő kondi és sport között", icon: "moon.fill", hue: .sleep, status: "ezen a héten", quiet: true, pressed: true, inset: true) { rest(g) }
            }
        }
        if let w = week { PSportHints(lines: sportHints(w), why: why) }
    }

    private func map(_ b: SportBodyWeek) -> some View {
        let heat = sportBodyHeat(b, mode).map { NKBodyHeat(muscle: $0.muscle, level: $0.level) }
        return PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: .load, lead: true) {
            VStack(alignment: .leading, spacing: 14) {
                NKFlowRow(spacing: 8, rowSpacing: 8) {
                    ForEach(SportMapMode.allCases, id: \.self) { m in
                        PCChip(m.label(sportName: sportName), selected: m == mode) {
                            if reduceMotion { mode = m } else { withAnimation(PCMotion.component) { mode = m } }
                        }
                        .accessibilityLabel(m.label(sportName: sportName))
                    }
                }
                NKBodyMap(heat, hue: mode == .gym ? .mozgas : .sport, views: .both)
                    .frame(height: 230).frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(sportMapLabel(b, mode, sportName: sportName))
                Text(sportMapLine(b, mode, sportName: sportName)).font(PCFont.body).foregroundStyle(PC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                if let note = sportUnknownNote(b) {
                    HStack(alignment: .top, spacing: 8) {
                        PCSymbol("bolt.fill").font(.footnote).foregroundStyle(PCHue.load.text).padding(.top, 2)
                            .accessibilityHidden(true)
                        Text(note).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
                let figures = head ? sportTestFigures(b, gaps: gaps) : []
                if !figures.isEmpty { PSportFigures(figures: figures) }
            }
        }
    }

    private func shoulderChart(_ s: SportShoulder) -> some View {
        let bars = sportShoulderBars(s)
        return VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .bottom) {
                GeometryReader { g in
                    let y = g.size.height * (1 - 7.0 / 10)
                    Path { p in p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: g.size.width, y: y)) }
                        .stroke(PC.worse.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    Text("7").font(.caption2.weight(.medium)).foregroundStyle(PC.ink3).position(x: g.size.width - 6, y: y - 8)
                }
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(Array(bars.enumerated()), id: \.offset) { _, b in
                        if let v = b.value {
                            RoundedRectangle(cornerRadius: 5).fill(b.lit ? PSport.sport.strong : PSport.sport.strong.opacity(0.45))
                                .frame(height: max(4, CGFloat(v / 10) * 100)).frame(maxWidth: .infinity)
                        } else {
                            RoundedRectangle(cornerRadius: 5).fill(PC.ink3.opacity(0.16)).frame(height: 4).frame(maxWidth: .infinity)
                        }
                    }
                }
            }
            .frame(height: 100)
            HStack(spacing: 10) {
                ForEach(Array(bars.enumerated()), id: \.offset) { _, b in
                    Text(b.label).font(.caption2).foregroundStyle(b.current ? PC.ink : PC.ink3)
                        .lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity)
                }
            }
            Text(sportShoulderSentence(s)).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sportShoulderLabel(s) + " " + sportShoulderSentence(s))
    }

    private func rest(_ g: SportGaps) -> some View {
        let rows = sportRestRows(g)
        return VStack(spacing: 9) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, r in
                HStack(spacing: 10) {
                    Text(r.day).font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.ink).frame(width: 38, alignment: .leading)
                    GeometryReader { geo in
                        let x: (Double) -> CGFloat = { geo.size.width * CGFloat((min(23, max(6, $0)) - 6) / 17) }
                        let sorted = r.blocks.sorted { $0.from < $1.from }
                        ZStack(alignment: .leading) {
                            Capsule().fill(PC.ink3.opacity(0.16)).frame(height: 8)
                            ForEach(Array(sorted.dropFirst().enumerated()), id: \.offset) { i, b in
                                let prev = sorted[i]
                                if b.from > prev.to {
                                    Rectangle().fill(PC.ink3.opacity(0.35)).frame(width: x(b.from) - x(prev.to), height: 2).offset(x: x(prev.to))
                                }
                            }
                            ForEach(Array(sorted.enumerated()), id: \.offset) { _, b in
                                Capsule().fill(PSport.layer(gym: b.gym).strong)
                                    .opacity(b.done ? 1 : 0.5)
                                    .frame(width: max(6, x(b.to) - x(b.from)), height: 12).offset(x: x(b.from))
                            }
                        }
                        .frame(maxHeight: .infinity)
                    }
                    .frame(height: 14)
                    Text(r.gap).font(PCFont.number(15, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink)
                        .lineLimit(1).minimumScaleFactor(0.7).frame(width: 64, alignment: .trailing)
                }
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)   // a strip with its day and hours: one line is the picture
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(r.accessibility)
            }
            HStack(spacing: 14) {
                key(PSport.gym.strong, "kondi")
                key(PSport.sport.strong, sportName.lowercased())
                Spacer(minLength: 0)
            }
            .padding(.top, 2)
            .accessibilityHidden(true)
            Text(sportRestSentence(g)).font(PCFont.footnote).foregroundStyle(PC.ink2)
                .fixedSize(horizontal: false, vertical: true).padding(.top, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func key(_ c: Color, _ text: String) -> some View {
        HStack(spacing: 6) {
            Capsule().fill(c).frame(width: 14, height: 8)
            Text(text).font(.caption).foregroundStyle(PC.ink2)
        }
    }
}
