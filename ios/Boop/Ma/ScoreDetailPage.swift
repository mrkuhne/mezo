import SwiftUI
import BoopCore
import BoopDesign

/// The shared pattern of the three score pages (spec §5.3, spike `VilagosRegen`, `mezo-r36n9.288.3`): back and info,
/// the title and the day, the big ring in the lit panel, two value cards, Boop's reading, „Miért nincs adat?" when the
/// ring is empty, the score's part of the day's timeline, and the trends against your own usual band.
struct ScoreDetailPage: View {
    let kind: ScoreKind
    let onBack: () -> Void
    let onChat: () -> Void

    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @State private var info = false

    private var brief: Brief? { morning?.brief }
    private var content: ScoreDetailContent { ScoreDetailContent(kind: kind, brief: brief, vitals: vitals?.readings ?? [:],
                                                                 vitalsUnavailable: vitals?.unavailable ?? true) }

    @Environment(\.dynamicTypeSize) private var typeSize

    @ViewBuilder private func valueCards(_ c: ScoreDetailContent) -> some View {
        ForEach(c.values.indices, id: \.self) { i in
            let v = c.values[i]
            ScoreValueCard(value: v, hue: c.hue)
        }
    }

    var body: some View {
        let c = content
        ScrollView {
            VStack(spacing: RZ.Space.l) {
                hero(c)
                VStack(spacing: RZ.Space.m) {
                    // side by side; stacked at the accessibility text sizes, where two would clip
                    if typeSize.isAccessibilitySize {
                        VStack(spacing: 12) { valueCards(c) }
                    } else {
                        // Regeneráció's two cards are equally tall
                        HStack(alignment: .top, spacing: 12) { valueCards(c) }
                            .fixedSize(horizontal: false, vertical: c.breakdown != nil)
                    }
                    if let week = c.week { ScoreValueCard(value: week, hue: c.hue) }
                    if let b = c.breakdown {
                        if let warning = b.warning { RegeneracioWarningCard(text: warning) }
                        if let why = c.whyNoData { whyCard(why, hue: c.hue) }
                        RegeneracioSumCard(breakdown: b, score: c.ring.percent, hue: c.hue)
                    }
                    if let reading = c.reading {
                        VKBoopMessageCard(title: reading.title, text: reading.text, time: brief.map { maClock($0.generatedAt) },
                                          lineLimit: 8, onOpen: onChat)
                    }
                    if c.breakdown == nil, let why = c.whyNoData { whyCard(why, hue: c.hue) }
                    if !c.timeline.isEmpty { MaTimeline(entries: c.timeline, brief: brief) }
                    if !c.trends.isEmpty {
                        VKSectionTitle("Trendek")
                        ForEach(c.trends.indices, id: \.self) { i in
                            let t = c.trends[i]
                            VKTrendCard(icon: t.icon, title: t.title, value: t.value, unit: t.unit, status: t.status,
                                        series: t.series, band: t.band, hue: c.hue.strong, accessibility: t.accessibility)
                        }
                    }
                }
                .padding(.horizontal, RZ.Space.page)
            }
            .padding(.bottom, 60)
        }
        .scrollIndicators(.hidden)
        .background { RZGround(tone) }
        .vkPageBar(onBack: onBack) { VKRoundButton("info.circle", label: "Mit jelent ez a pontszám?") { info = true } }
        .task { await vitals?.load() }
        .sheet(isPresented: $info) {
            ScoreInfoSheet(kind: kind)
                .vkSheetStyle()
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    /// The page's ground follows the score: Terhelés ember, Regeneráció silver-teal, Alvás lilac.
    private var tone: RZTone {
        switch kind {
        case .terheles: .edzes
        case .regeneracio: .test
        case .alvas: .naplo
        }
    }

    /// The compact head every deep page inherits, then the score's gauge medallion — the same coin the reader tapped
    /// on Ma, grown to the page's hero (the zoom carries it) — with its word and the line against the usual.
    private func hero(_ c: ScoreDetailContent) -> some View {
        VStack(spacing: RZ.Space.l) {
            VKPageHead(kind.title, line: "Ma · \(maShortDate(Date()))").padding(.top, 6)
            VStack(spacing: 12) {
                RZGaugeMedal(value: c.ring.fraction, text: c.ring.dialText ?? "–", unit: c.heroWord.isEmpty ? nil : c.heroWord,
                             hue: c.ring.dialHue.strong, hue2: c.ring.dialHue.light,
                             band: c.ring.dialBand.map { ($0.lowerBound / 100)...($0.upperBound / 100) }, size: 212)
                    .overlay(alignment: .topTrailing) { if c.ring.over { RZTag("100+", color: c.ring.dialHue.text) } }
                if c.ring.percent == nil {
                    Text("Nincs mai adat").font(.subheadline.weight(.semibold)).foregroundStyle(RZ.ink3)
                }
                if !c.baseline.isEmpty {
                    Text(c.baseline).font(.subheadline).foregroundStyle(RZ.ink2).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(c.baseline.isEmpty ? c.ring.accessibility : "\(c.ring.accessibility). \(c.baseline)")
            .rzHeroPane(padding: 22)
            .padding(.horizontal, RZ.Space.page)
        }
        .frame(maxWidth: .infinity)
    }

    private func whyCard(_ text: String, hue: VKHue) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                RZMedal("questionmark", size: 34, style: .hue(hue.text))
                Text("Miért nincs adat?").font(RZType.title).foregroundStyle(RZ.ink).accessibilityAddTraits(.isHeader)
            }
            Text(text).font(.body).foregroundStyle(RZ.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .rzPane()
        .accessibilityElement(children: .combine)
    }
}

/// A score page's value card in the Kaja-minta look (§12.2, `mezo-r36n9.288.24`): glass washed in the score's hue, the
/// value's glossy 3D icon in the head, the big number, how it sits against your usual and the note.
struct ScoreValueCard: View {
    let value: ScoreDetailContent.Value
    let hue: VKHue
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                RZMedal(value.icon, size: 30, style: .hue(hue.text))
                Text(value.title).rzLabel(RZ.ink2).lineLimit(2).minimumScaleFactor(0.75)
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value.value ?? "–").font(RZType.number(30)).foregroundStyle(value.value == nil ? RZ.ink3 : RZ.ink)
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text(value.unit).font(.subheadline.weight(.semibold)).foregroundStyle(RZ.ink3)
            }
            if let delta = value.delta {
                Text(delta).font(.caption.weight(.semibold)).foregroundStyle(value.deltaColor)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(value.note).font(.caption).foregroundStyle(RZ.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .rzPane(padding: 16)
        .accessibilityElement(children: .combine)
    }
}

/// „dec. 7."
func maShortDate(_ date: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "hu_HU")
    f.dateFormat = "MMM d."
    return f.string(from: date)
}

/// What each score means, in the owner's words (the ⓘ button).
struct ScoreInfoSheet: View {
    let kind: ScoreKind
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(kind.title).font(RZType.hero).foregroundStyle(RZ.ink)
                Text(text).font(.body).lineSpacing(3).foregroundStyle(RZ.ink2)
            }
            .padding(24)
        }
        .vkScheme()
    }

    private var text: String {
        switch kind {
        case .regeneracio:
            "Mennyire pihented ki magad, 0 és 100 között. 70-ről indul, ez egy átlagos jó nap. Ehhez adódik vagy ebből megy "
            + "le az, mennyit aludtál tegnap és az előző napokban, hogyan áll a nyugalmi pulzusod a saját szokásodhoz képest, "
            + "és mennyire volt kemény a tegnapi nap. A reggeli válaszaid legfeljebb 10 pontot mozdítanak rajta, a kímélő mód "
            + "pedig felülről korlátozza. Ami hiányzik, azt kihagyom, és kiírom; ha a tegnapi éjszaka és a mai pulzus sincs "
            + "meg, becslést mutatok. Tájékoztatás, nem orvosi vélemény."
        case .alvas:
            "Az éjszakád pontszáma: 70 %-ban az, hogy mennyit aludtál a célodhoz képest, 30 %-ban a minősége "
            + "(mélyalvás, ébredések). Az órádról vagy a kézzel rögzített alvásból jön."
        case .terheles:
            "A mai terhelésed: az edzéseid, a sport és a lépéseid. Konditeremben az elvégzett sorozatok és a nehézségük "
            + "számít, a pihenő nem; sportnál az idő és az, mennyire érezted keménynek. A lépések magukban legfeljebb 25 %-ot adnak. "
            + "100 % a te kemény napod az elmúlt 4 hétből, de túl is mehetsz rajta; amíg kevés az edzésnapod, egy közös "
            + "skálát használok. Az elmúlt 7 nap összevetése tájékoztató, nem jelez sérülésveszélyt. "
            + "A számlap szélén világító sáv a mai célod, a Regenerációdból számolva: kipihenten több fér bele, fáradtan kevesebb."
        }
    }
}
