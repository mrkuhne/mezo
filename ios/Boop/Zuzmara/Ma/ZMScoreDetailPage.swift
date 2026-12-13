import SwiftUI
import BoopCore
import BoopDesign

/// Ma's detail page in Atlas · Zúzmara (mezo-r36n9.439): Terhelés · Regeneráció · Alvás, the same content as
/// `ScoreDetailPage` (`ScoreDetailContent`: values, week, the Regeneráció sum, Atlas's reading, why no data, the
/// day's timeline, trends, the „Mit jelent?" sheet) on the frost board. The dial grows out of the Ma focus tile
/// (zoom transition from the shell).
struct ZMScoreDetailPage: View {
    let kind: ScoreKind
    let onBack: () -> Void
    let onChat: () -> Void

    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @State private var info = false

    private var brief: Brief? { morning?.brief }
    private var content: ScoreDetailContent {
        ScoreDetailContent(kind: kind, brief: brief, vitals: vitals?.readings ?? [:], vitalsUnavailable: vitals?.unavailable ?? true)
    }

    var body: some View {
        let c = content
        ZMPage(compactTitle: kind.title) {
            head
        } content: {
            VStack(spacing: ZM.gap) {
                hero(c).zmReveal(0)
                values(c).zmReveal(1)
                if let week = c.week { valueTile(week).zmReveal(2) }
                if let b = c.breakdown {
                    if let warning = b.warning { ZMErrorTile(warning) }
                    if let why = c.whyNoData { whyTile(why) }
                    sum(b, score: c.ring.percent).zmReveal(3)
                }
                if let reading = c.reading { readingTile(reading).zmReveal(4) }
                if c.breakdown == nil, let why = c.whyNoData { whyTile(why) }
                if !c.timeline.isEmpty { ZMMaTimeline(entries: c.timeline).zmReveal(5) }
                if !c.trends.isEmpty {
                    ZMSectionHead("Trendek")
                    ForEach(c.trends.indices, id: \.self) { i in trendTile(c.trends[i]).zmReveal(6 + i) }
                }
            }
        }
        .task { await vitals?.load() }
        .sheet(isPresented: $info) { ScoreInfoSheet(kind: kind).vkSheetStyle() }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var head: some View {
        HStack(alignment: .top, spacing: 10) {
            ZMCoinButton(.back, label: "Vissza", action: onBack)
            VStack(alignment: .leading, spacing: 2) {
                Text("ATLAS · MA").font(.caption.weight(.bold)).tracking(3).foregroundStyle(ZM.glacier)
                Text(kind.title).font(.system(.largeTitle, weight: .light)).foregroundStyle(ZM.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(ZMDay.dateLine(ZMDay.today())).font(.subheadline).foregroundStyle(ZM.ink2)
            }
            Spacer()
            ZMCoinButton(.spark, label: "Mit jelent ez a pontszám?") { info = true }
        }
        .padding(.top, 8)
    }

    private func hero(_ c: ScoreDetailContent) -> some View {
        ZMTile(.slate, padding: 20) {
            VStack(spacing: 12) {
                ZMDial(value: c.ring.percent.map { Double(min($0, 100)) }, max: 100, band: c.ring.dialBand,
                       text: c.ring.dialText, word: c.heroWord.isEmpty ? (c.ring.over ? "felett" : nil) : c.heroWord, size: 200)
                    .vkZoomPage(ShellPage.score(kind))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(c.ring.accessibility)
                if c.ring.percent == nil {
                    Text("Nincs mai adat").font(.subheadline.weight(.semibold)).foregroundStyle(ZM.onSlate2)
                }
                if !c.baseline.isEmpty {
                    Text(c.baseline).font(.subheadline).foregroundStyle(ZM.onSlate2).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder private func values(_ c: ScoreDetailContent) -> some View {
        let vs = c.values
        if vs.count == 2 {
            ZMPair { valueTile(vs[0]) } b: { valueTile(vs[1]) }
        } else {
            VStack(spacing: ZM.gap) { ForEach(vs.indices, id: \.self) { valueTile(vs[$0]) } }
        }
    }

    private func valueTile(_ v: ScoreDetailContent.Value) -> some View {
        ZMTile(.milk, padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                ZMLabel(v.title)
                ZMNumeral(v.value ?? "–", unit: v.unit, size: 34)
                if let d = v.delta {
                    Text(d).font(.caption.weight(.semibold)).foregroundStyle(ZM.glacier).fixedSize(horizontal: false, vertical: true)
                }
                Text(v.note).font(.caption).foregroundStyle(ZM.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func sum(_ b: Brief.Regeneracio, score: Int?) -> some View {
        ZMTile(.milk, padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    ZMLabel("Miből jött össze")
                    Spacer()
                    Text("\(b.possibleSignals) adatból \(b.usedSignals)").font(.caption).foregroundStyle(ZM.ink3)
                }
                ForEach(b.contributors) { c in
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c.label).font(.subheadline.weight(.semibold)).foregroundStyle(c.points == nil ? ZM.ink2 : ZM.ink)
                            Text(c.detail).font(.footnote).foregroundStyle(ZM.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        ZMCoin(RegeneracioSumCard.pointsText(c.points), label: nil, progress: nil,
                               style: (c.points ?? 0) > 0 ? .filled : .outline, size: 44)
                    }
                    .accessibilityElement(children: .combine)
                    Rectangle().fill(ZM.hairline).frame(height: 1)
                }
                if let score {
                    HStack(alignment: .firstTextBaseline) {
                        Text("70-ről indul, ez egy átlagos jó nap").font(.footnote).foregroundStyle(ZM.ink3)
                        Spacer(minLength: 8)
                        Text("= \(score)").font(.system(.title3, design: .rounded).weight(.light)).monospacedDigit().foregroundStyle(ZM.ink)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("70-ről indul, összesen \(score)")
                }
            }
        }
    }

    private func readingTile(_ r: ScoreDetailContent.Reading) -> some View {
        Button(action: onChat) {
            ZMWindow(.ma, height: 210) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        ZMGlyphView(.atlas, size: 15).foregroundStyle(.white)
                        Text(brief.map { "Atlas · \(maClock($0.generatedAt))" } ?? "Atlas").font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
                    }
                    Text(r.title).font(.system(.title3, design: .serif).weight(.medium)).foregroundStyle(.white)
                    Text(r.text).font(.system(.callout, design: .serif)).italic().foregroundStyle(.white.opacity(0.92))
                        .lineLimit(6).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .buttonStyle(ZMPressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
    }

    private func whyTile(_ text: String) -> some View {
        ZMTile(.tinted, padding: 16) {
            VStack(alignment: .leading, spacing: 6) {
                ZMLabel("Miért nincs adat?")
                Text(text).font(.body).foregroundStyle(ZM.ink).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func trendTile(_ t: ScoreDetailContent.Trend) -> some View {
        ZMTile(.milk, padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    ZMLabel(t.title)
                    Spacer()
                    if let s = t.status { ZMChip(s.text, dot: s.color) }
                }
                ZMNumeral(t.value ?? "–", unit: t.unit, size: 30)
                ZMSpark(t.series, band: t.band).frame(height: 64)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(t.accessibility)
    }
}
