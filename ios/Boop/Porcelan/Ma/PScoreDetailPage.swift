import SwiftUI
import BoopCore
import BoopDesign

/// ATLAS · Porcelán — a score's detail page (Regeneráció, Terhelés, Alvás), the representative Ma detail. Same content
/// as the shipping `ScoreDetailPage` (`ScoreDetailContent`), new face: a one-row sub-page header (back · wordmark ·
/// info), the dial on the plinth, the values as pressed-in wells (they are read, not tapped), Atlas's reading, the
/// sum of signals, the score's part of the timeline and the trends against the usual band. Synced with today's page in
/// the Ma aloldalai run (`mezo-r36n9.421.12`): the Porcelán explainer sheet, Atlas's name, the spoken dial.
struct PScoreDetailPage: View {
    let kind: ScoreKind
    let onBack: () -> Void
    /// Opens the chat with this question written in.
    let onChat: (String) -> Void

    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var info = false
    #if DEBUG
    @MainActor private static var stillInfoShown = false
    #endif

    private var brief: Brief? { morning?.brief }
    private var content: ScoreDetailContent {
        ScoreDetailContent(kind: kind, brief: brief, vitals: vitals?.readings ?? [:], vitalsUnavailable: vitals?.unavailable ?? true)
    }
    /// The score's own hue, not Ma's teal: another area's data wears its own hue (owner 2026-12-19, „saját szín (A)")
    private var hue: PCHue { content.ring.pcHue }
    /// The week comparison just arrived after he saw it waiting: it wears the small „új" mark once.
    @State private var weekIsNew = false
    private var lean: PCLean { kind == .terheles ? .warm : .cool }

    var body: some View {
        let c = content
        // the shared page frame: the pinned header gets its shelf once content runs under it (it overlapped the
        // header's buttons in the prototype)
        PCPage(tab: .ma, lean: lean, shelfAfter: landscape == nil ? 6 : 14) {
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
            values(c)
            if let b = c.breakdown {
                if let warning = b.warning { warningWell(warning) }
                if let why = c.whyNoData { whyWell(why) }
                sumGroup(b, score: c.ring.percent)
            }
            if let reading = c.reading {
                PCAtlasNote(title: PScoreText.readingTitle(reading.title), text: reading.text,
                            stamp: brief.map { "ma \(maClock($0.generatedAt))" }, door: "Beszéljük meg",
                            onOpen: { onChat(PScoreText.question(kind, percent: c.ring.percent)) })
            }
            if c.breakdown == nil, let why = c.whyNoData { whyWell(why) }
            if !c.timeline.isEmpty {
                // the title is the caller's since Ma names its own („A nap menete", mezo-r36n9.532)
                VStack(alignment: .leading, spacing: 14) {
                    PCGroupHead("Idővonal")
                    PMaTimeline(entries: c.timeline, brief: brief)
                }
            }
            if !c.trends.isEmpty { trends(c.trends) }
        }
        .task {
            #if DEBUG
            // stills: `-pScoreInfo YES` opens the explainer with the page, once per launch (the task runs again
            // when the page reappears, e.g. back from the chat)
            if UserDefaults.standard.bool(forKey: "pScoreInfo"), !Self.stillInfoShown { Self.stillInfoShown = true; info = true }
            #endif
            await vitals?.load()
        }
        .sheet(isPresented: $info) {
            PScoreInfoSheet(kind: kind).pcSheetStyle()
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: - Hero: the dial on the plinth

    private var scene: String { switch kind { case .terheles: "terheles"; case .regeneracio: "regen"; case .alvas: "ebredes" } }

    /// The landscape the dial and the figure stand in (owner, 2026-12-31). Alvás gets its own (`.night`, drawn and ready)
    /// together with its new page (mezo-r36n9.595).
    private var landscape: PCLandscapeScene? { switch kind { case .terheles: .peaks; case .regeneracio: .lake; case .alvas: nil } }

    private func hero(_ c: ScoreDetailContent) -> some View {
        VStack(spacing: 12) {
            Text(kind.title).font(PCFont.group).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
            PCBeside(scene, height: 196, maxWidth: 150) {
            ZStack(alignment: .bottom) {
                Ellipse().fill(PC.shade(0.10)).frame(width: 210, height: 26).blur(radius: 8).offset(y: 14)
                    .accessibilityHidden(true)
                PCDial(value: c.ring.percent.map(Double.init), hue: hue, band: c.ring.pcBand, size: 200,
                       valueText: c.ring.percent.map { "\($0)" }, over: c.ring.over, accessibilityName: kind.title)
            }
            }
            // the dial speaks as on the old page (the score, its caption and the band); the figure stays silent
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(c.ring.accessibility)
            if !c.heroWord.isEmpty {
                PCStatusPill(c.heroWord, hue: hue)
            } else if c.ring.percent == nil {
                Text("Nincs mai adat").font(PCFont.bodyStrong).foregroundStyle(PC.ink3)
            }
            if !c.baseline.isEmpty {
                Text(c.baseline).font(PCFont.body).foregroundStyle(PC.ink2).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
        .pcLandscape(landscape)
    }

    // MARK: - Values: read-only wells

    @ViewBuilder private func values(_ c: ScoreDetailContent) -> some View {
        // a week that still waits takes the full width: its count needs the room (mezo-r36n9.526)
        let waitingWeek = c.week.flatMap { $0.wait == nil ? nil : $0 }
        let all = c.values + (waitingWeek == nil ? (c.week.map { [$0] } ?? []) : [])
        let columns = typeSize.isAccessibilitySize ? [GridItem(.flexible())]
            : [GridItem(.flexible(), spacing: PC.gap), GridItem(.flexible(), spacing: PC.gap)]
        VStack(spacing: PC.gap) {
            LazyVGrid(columns: columns, alignment: .leading, spacing: PC.gap) {
                ForEach(all.indices, id: \.self) { i in valueWell(all[i], isNew: weekIsNew && all[i].title == c.week?.title) }
            }
            if let waitingWeek, let wait = waitingWeek.wait { waitWell(waitingWeek, wait) }
        }
        // a week with neither a count nor a number is nothing to remember or to mark
        .pNewMark("terheles.week", waiting: c.week.flatMap { $0.wait != nil ? true : ($0.value != nil ? false : nil) },
                  isNew: $weekIsNew)
    }

    /// The week comparison while it still waits: its title, what there is of what it needs, and what comes after.
    private func waitWell(_ v: ScoreDetailContent.Value, _ wait: WaitProgress) -> some View {
        PCWell(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    PCGlyphSeat(v.icon, hue: hue, size: 30).opacity(0.6)
                    Text(v.title).font(PCFont.label).foregroundStyle(PC.ink2).lineLimit(2).minimumScaleFactor(0.8)
                }
                .accessibilityHidden(true)
                PCWaitLine(wait, sentence: v.waitSentence, hue: hue)
                    .accessibilityLabel(PCWaitWords.spoken(title: v.title, state: .init(wait), sentence: v.waitSentence))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func valueWell(_ v: ScoreDetailContent.Value, isNew: Bool = false) -> some View {
        PCWell(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    PCGlyphSeat(v.icon, hue: hue, size: 30)
                    Text(v.title).font(PCFont.label).foregroundStyle(PC.ink2).lineLimit(2).minimumScaleFactor(0.8)
                    if isNew { PCNewMark() }
                }
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(v.value ?? "–").font(PCFont.number(28, .semibold, relativeTo: .title))
                        .foregroundStyle(v.value == nil ? PC.ink3 : PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                        .contentTransition(.numericText())
                    Text(v.unit).font(PCFont.bodyStrong).foregroundStyle(PC.ink3)
                }
                if let delta = v.delta {
                    Text(delta).font(.caption.weight(.semibold)).foregroundStyle(v.deltaColor)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(v.note).font(.caption).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Regeneráció: the sum of signals

    private func sumGroup(_ b: Brief.Regeneracio, score: Int?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            PCCalmCard("Miből jött össze", icon: "chart.bar.fill", hue: .recovery, status: "\(b.possibleSignals) adatból \(b.usedSignals)") {
                VStack(spacing: 0) {
                    ForEach(Array(b.contributors.enumerated()), id: \.element.id) { i, c in
                        if i > 0 { PCRule() }
                        sumRow(c, wait: c.key == "pulzus" && c.points == nil ? b.pulseWait.flatMap { $0.state == .collecting && $0.isShort ? $0 : nil } : nil)
                    }
                    if let score {
                        PCRule()
                        HStack(alignment: .firstTextBaseline) {
                            Text("70-ről indul, ez egy átlagos jó nap").font(.footnote).foregroundStyle(PC.ink3)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 8)
                            Text("= \(score)").font(PCFont.number(22, .bold, relativeTo: .title3)).foregroundStyle(PC.ink).fixedSize()
                        }
                        .padding(.horizontal, 18).padding(.vertical, 14)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("70-ről indul, ez egy átlagos jó nap. Összesen \(score).")
                    }
                }
            }
        }
    }

    /// The sentence counts the same thing, and to the same number, as the line above it.
    static func pulseWaitSentence(_ wait: WaitProgress?) -> String {
        let count = wait?.counts.first
        let word = count.map { waitUnitWord($0.unit) }.flatMap { $0.isEmpty ? nil : $0 } ?? "mérés"
        return "\(waitNumberWord(count?.need ?? 7)) \(word) után a saját szokásos pulzusodhoz mérlek."
    }

    private func sumRow(_ c: Brief.Regeneracio.Contributor, wait: WaitProgress? = nil) -> some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 12))
        let points = c.points ?? 0
        return layout {
            PCGlyphSeat(Self.symbol(c.key), hue: c.points == nil ? .neutral : hue, size: 36)
                .opacity(c.points == nil ? 0.55 : 1)
            VStack(alignment: .leading, spacing: 3) {
                Text(c.label).font(PCFont.bodyStrong).foregroundStyle(c.points == nil ? PC.ink2 : PC.ink)
                if let wait {
                    // the pulse has no usual value yet: what there is of what it needs, in the detail's place
                    PCWaitLine(wait, sentence: Self.pulseWaitSentence(wait), hue: hue).padding(.top, 3)
                } else {
                    Text(c.detail).font(.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            if !stacked { Spacer(minLength: 8) }
            Text(RegeneracioSumCard.pointsText(c.points))
                .font(PCFont.number(22, .semibold, relativeTo: .title2)).fixedSize()
                .foregroundStyle(c.points == nil ? PC.ink3 : points > 0 ? PC.better : points < 0 ? PC.worse : PC.ink2)
        }
        .padding(.horizontal, 18).padding(.vertical, 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(wait.map { PCWaitWords.spoken(title: c.label, state: .init($0), sentence: Self.pulseWaitSentence($0)) } ?? c.spoken)
    }

    /// The score's own glyph (the explainer sheet's head).
    static func glyph(_ kind: ScoreKind) -> String {
        switch kind {
        case .regeneracio: symbol("regen")
        case .terheles: symbol("terheles")
        case .alvas: symbol("alvas")
        }
    }

    static func symbol(_ key: String) -> String {
        switch key {
        case "alvas": "moon.zzz.fill"
        case "pulzus": "heart.fill"
        case "terheles": "flame.fill"
        case "checkin": "face.smiling"
        case "kimelo": "bed.double.fill"
        default: "leaf.fill"
        }
    }

    private func warningWell(_ text: String) -> some View {
        PCWell {
            HStack(alignment: .top, spacing: 12) {
                PCGlyphSeat("exclamationmark", hue: .load, size: 34)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Több jel egyszerre").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    Text(text).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func whyWell(_ text: String) -> some View {
        PCWell {
            HStack(alignment: .top, spacing: 12) {
                PCGlyphSeat("questionmark", hue: .neutral, size: 34)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Miért nincs adat?").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    Text(text).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Trends: a free carousel under a bare head (never a carousel inside a card)

    private func trends(_ list: [ScoreDetailContent.Trend]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            PCGroupHead("Trendek", line: "A szokásos sávodhoz mérve")
            PCCarousel(items: list.indices.map { PTrendItem(index: $0) }, pageWidthFraction: 0.8) { item in
                trendTile(list[item.index])
            }
        }
    }

    private func trendTile(_ t: ScoreDetailContent.Trend) -> some View {
        PCWell(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    PCGlyphSeat(t.icon, hue: hue, size: 30)
                    Text(t.title).font(PCFont.label).foregroundStyle(PC.ink2).lineLimit(2)
                    Spacer(minLength: 0)
                }
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(t.value ?? "–").font(PCFont.number(26, .semibold, relativeTo: .title2))
                        .foregroundStyle(t.value == nil ? PC.ink3 : PC.ink)
                    Text(t.unit).font(PCFont.bodyStrong).foregroundStyle(PC.ink3)
                    Spacer(minLength: 0)
                    if let s = t.status {
                        HStack(spacing: 4) {
                            PCSymbol(s.icon)
                            Text(s.text)
                        }
                        .font(.caption.weight(.semibold)).foregroundStyle(s.color).lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
                PCSpark(values: t.series, hue: hue, target: t.band.map { ($0.lowerBound + $0.upperBound) / 2 })
                    .frame(height: 64)
            }
        }
        .frame(minHeight: 190)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(t.accessibility)
    }
}

/// The Porcelán score page's own words (pure, tested in `PScoreTextTests`).
enum PScoreText {
    /// What „Beszéljük meg" writes into the chat (`mezo-r36n9.595`).
    static func question(_ kind: ScoreKind, percent: Int?) -> String {
        switch kind {
        case .regeneracio:
            "Beszéljük meg a mai regenerációmat!" + (percent.map { " \($0) pontot kaptam." } ?? "") + " Mi húzza le, és mit tegyek érte ma?"
        case .terheles:
            "Beszéljük meg a mai terhelésemet!" + (percent.map { " Eddig \($0) százaléknál tartok." } ?? "") + " Mennyi fér még bele ma?"
        case .alvas:
            "Beszéljük meg a mai alvásomat!" + (percent.map { " \($0) pontot kaptam." } ?? "") + " Mire figyeljek ma este?"
        }
    }
    /// Atlas's note already carries the name „ATLAS", so the old default title („Boop olvasata") is dropped rather
    /// than renamed; a real headline from the brief stays.
    static func readingTitle(_ title: String) -> String? {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty || t == "Boop olvasata" ? nil : t
    }
}

private struct PTrendItem: Identifiable { let index: Int; var id: Int { index } }
