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
            VStack(spacing: VK.gap) {
                hero(c)
                VStack(spacing: VK.gap) {
                    // side by side; stacked at the accessibility text sizes, where two would clip
                    if typeSize.isAccessibilitySize {
                        VStack(spacing: 12) { valueCards(c) }
                    } else {
                        HStack(alignment: .top, spacing: 12) { valueCards(c) }
                    }
                    if let week = c.week { ScoreValueCard(value: week, hue: c.hue) }
                    if let reading = c.reading {
                        VKBoopMessageCard(title: reading.title, text: reading.text, time: brief.map { maClock($0.generatedAt) },
                                          lineLimit: 8, onOpen: onChat)
                    }
                    if let why = c.whyNoData { whyCard(why, hue: c.hue) }
                    if !c.timeline.isEmpty { MaTimeline(entries: c.timeline, brief: brief) }
                    if !c.trends.isEmpty {
                        VKSectionTitle("Trendek")
                        ForEach(c.trends.indices, id: \.self) { i in
                            let t = c.trends[i]
                            VKTrendCard(icon: t.icon, title: t.title, value: t.value, unit: t.unit, status: t.status,
                                        series: t.series, band: t.band, hue: c.hue.strong, accessibility: t.accessibility)
                                .vkTint(c.hue.strong, at: .topTrailing, strength: 0.12)
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 60)
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
        .overlay(alignment: .top) {
            VKTopButtons(onBack: onBack, onInfo: { info = true })
                .padding(.horizontal, 16).padding(.top, 4)
        }
        .task { await vitals?.load() }
        .sheet(isPresented: $info) {
            ScoreInfoSheet(kind: kind)
                .presentationDetents([.medium, .large])
                .presentationBackground(VK.ground)
                .presentationDragIndicator(.visible)
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private func hero(_ c: ScoreDetailContent) -> some View {
        VStack(spacing: 14) {
            VStack(spacing: 4) {
                Text(kind.title).font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("Ma, \(maShortDate(Date()))").font(.title3).foregroundStyle(VK.ink2)
            }
            .padding(.top, 58)
            // the app's dial (owner 2026-12-07, `.288.15`): the Terhelés target band lights the rim, over 100 % a
            // bright bar at the arc's end; the word under the number is the score's verdict
            VStack(spacing: 6) {
                VKDialRing(value: c.ring.percent.map(Double.init), word: c.heroWord.isEmpty ? nil : c.heroWord,
                           hue: c.ring.dialHue, band: c.ring.dialBand, state: c.ring.dialState, size: 230,
                           valueText: c.ring.dialText, accessibilityName: kind.title, over: c.ring.over)
                if c.ring.percent == nil && c.ring.learning == nil {
                    Text("Nincs mai adat").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink3)
                }
            }
            .frame(minHeight: 240)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(c.ring.accessibility)
            if !c.baseline.isEmpty {
                Text(c.baseline).font(.subheadline).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 16)
        .padding(.bottom, 26)
        .background { VKHeroPanel(tone: c.ring.percent == nil && c.ring.learning == nil ? .nodata : c.tone) }
    }

    private func whyCard(_ text: String, hue: VKHue) -> some View {
        VKCard {
            VStack(alignment: .leading, spacing: 8) {
                VKGlossCardHead(symbol: "questionmark.circle.fill", art: "ikon-question", hue: hue.light, title: "Miért nincs adat?", arrow: false)
                Text(text).font(.body).foregroundStyle(VK.ink.opacity(0.88)).fixedSize(horizontal: false, vertical: true)
            }
        }
        .vkTint(hue.strong, at: .topLeading, strength: 0.14)
        .accessibilityElement(children: .combine)
    }
}

/// A score page's value card in the Kaja-minta look (§12.2, `mezo-r36n9.288.24`): glass washed in the score's hue, the
/// value's glossy 3D icon in the head, the big number, how it sits against your usual and the note.
struct ScoreValueCard: View {
    let value: ScoreDetailContent.Value
    let hue: VKHue
    var body: some View {
        VKCard(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    VKGlossIcon(symbol: value.icon, hue: hue.light, size: 15, art: value.art).frame(width: 28, height: 28)
                    Text(value.title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        .lineLimit(2).minimumScaleFactor(0.75)
                }
                .padding(.horizontal, 14).padding(.vertical, 10)
                Rectangle().fill(VK.hairline).frame(height: 1)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(value.value ?? "–").font(.system(.title, design: .rounded).weight(.semibold)).monospacedDigit()
                            .foregroundStyle(value.value == nil ? VK.ink3 : VK.ink).lineLimit(1).minimumScaleFactor(0.6)
                        Text(value.unit).font(.headline).foregroundStyle(VK.ink3)
                    }
                    if let delta = value.delta {
                        Text(delta).font(.caption.weight(.semibold)).foregroundStyle(value.deltaColor)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(value.note).font(.caption).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 16).padding(.vertical, 14)
            }
        }
        .vkTint(hue.strong, at: .topLeading, strength: 0.20)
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
                Text(kind.title).font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                Text(text).font(.body).lineSpacing(3).foregroundStyle(VK.ink.opacity(0.88))
            }
            .padding(24)
        }
        .vkScheme()
    }

    private var text: String {
        switch kind {
        case .regeneracio:
            "Mennyire pihented ki magad. Az éjszakai alvásodból, a nyugalmi pulzusodnak a saját szokásodhoz mért "
            + "eltéréséből és a tegnapi terhelésből számolom, 0 és 100 % között. Az első két hétben még tanulom, mi a "
            + "szokásos nálad; addig a számlap közepén azt látod, hány éjszakát gyűjtöttem már."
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
