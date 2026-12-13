import SwiftUI
import BoopCore
import BoopDesign

/// A daily score's deep page in the Gleccser look (mezo-r36n9.430): Terhelés, Regeneráció or Alvás. The same
/// `ScoreDetailContent` as `ScoreDetailPage`, so every value, the Regeneráció breakdown, Atlas's reading, the
/// no-data reason, the day's timeline and the trends stay; only the composition and the look change.
/// The lens grows out of Ma's small one (the zoom transition), the values sit as two tiles, the trends as rows.
struct GLScoreDetail: View {
    let kind: ScoreKind
    let onBack: () -> Void
    let onChat: () -> Void

    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var info = false

    private var brief: Brief? { morning?.brief }
    private var content: ScoreDetailContent {
        ScoreDetailContent(kind: kind, brief: brief, vitals: vitals?.readings ?? [:], vitalsUnavailable: vitals?.unavailable ?? true)
    }

    var body: some View {
        let c = content
        GLDetailScaffold(kind.title, tint: kind.glTint, onBack: onBack) {
            GLIconButton("info.circle", label: "Mit jelent ez a pontszám?") { info = true }
        } content: {
            hero(c)
            values(c)
            if let b = c.breakdown {
                if let warning = b.warning { RegeneracioWarningCard(text: warning) }
                if let why = c.whyNoData { whyPane(why) }
                RegeneracioSumCard(breakdown: b, score: c.ring.percent, hue: c.hue)
            }
            if let reading = c.reading { readingPane(reading) }
            if c.breakdown == nil, let why = c.whyNoData { whyPane(why) }
            if !c.timeline.isEmpty { GLMaTimeline(entries: c.timeline, brief: brief) }
            if !c.trends.isEmpty { trends(c) }
        }
        .task { await vitals?.load() }
        .sheet(isPresented: $info) { ScoreInfoSheet(kind: kind).vkSheetStyle() }
    }

    // MARK: - The lens, its verdict and your usual

    private func hero(_ c: ScoreDetailContent) -> some View {
        let band = c.ring.dialBand.map { ($0.lowerBound / 100)...($0.upperBound / 100) }
        return VStack(spacing: GL.s3) {
            GLLens(value: c.ring.fraction, text: c.ring.dialText ?? "–", caption: c.heroWord.isEmpty ? nil : c.heroWord,
                   tint: kind.glTint, size: typeSize.isAccessibilitySize ? 180 : 220, band: band, over: c.ring.over)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(c.ring.accessibility)
            if c.ring.percent == nil {
                Text("Nincs mai adat").font(GLType.strong).foregroundStyle(GL.ink3)
            }
            Text("Ma · \(maShortDate(Date()))").glLabel()
            if !c.baseline.isEmpty {
                Text(c.baseline).font(GLType.callout).foregroundStyle(GL.ink2).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, GL.s3)
    }

    // MARK: - The values behind the score

    @ViewBuilder private func values(_ c: ScoreDetailContent) -> some View {
        VStack(spacing: GL.s3) {
            if typeSize.isAccessibilitySize {
                VStack(spacing: GL.s3) { ForEach(c.values.indices, id: \.self) { tile(c.values[$0]) } }
            } else {
                HStack(alignment: .top, spacing: GL.s3) { ForEach(c.values.indices, id: \.self) { tile(c.values[$0]) } }
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let week = c.week { tile(week) }
        }
    }

    private func tile(_ v: ScoreDetailContent.Value) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                GLBead(v.icon, tint: kind.glTint.strong, size: 32)
                Text(v.title).font(GLType.caption).foregroundStyle(GL.ink2).lineLimit(2)
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(v.value ?? "–").font(GLType.numberM).monospacedDigit().foregroundStyle(GL.ink)
                    .lineLimit(1).minimumScaleFactor(0.6)
                if v.value != nil, !v.unit.isEmpty { Text(v.unit).font(GLType.caption).foregroundStyle(GL.ink3) }
            }
            if let d = v.delta { Text(d).font(GLType.caption).foregroundStyle(v.deltaColor) }
            Text(v.note).font(GLType.caption).foregroundStyle(GL.ink3).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glFrost(radius: GL.rTile)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Atlas's reading, the no-data reason

    private func readingPane(_ r: ScoreDetailContent.Reading) -> some View {
        Button(action: onChat) {
            VStack(alignment: .leading, spacing: GL.s3) {
                HStack(spacing: 10) {
                    GLAtlasOrb(size: 28)
                    Text(r.title).glLabel()
                    Spacer(minLength: 8)
                    if let brief { Text(maClock(brief.generatedAt)).font(GLType.caption).foregroundStyle(GL.ink3) }
                }
                Text(r.text).font(GLType.body).foregroundStyle(GL.ink).lineLimit(8)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 4) {
                    Text("Beszéljük meg").font(GLType.strong)
                    Image(systemName: "arrow.right").font(.footnote.weight(.bold))
                }
                .foregroundStyle(GL.azure)
            }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
        }
        .buttonStyle(GLPressStyle())
        .glFrost()
        .accessibilityElement(children: .combine)
        .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
    }

    private func whyPane(_ text: String) -> some View {
        GLPane {
            VStack(alignment: .leading, spacing: 8) {
                Label("Miért nincs adat?", systemImage: "questionmark.circle").font(GLType.strong).foregroundStyle(GL.ink)
                Text(text).font(GLType.callout).foregroundStyle(GL.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Trends: rows with their own line against your usual band

    private func trends(_ c: ScoreDetailContent) -> some View {
        VStack(alignment: .leading, spacing: GL.s3) {
            GLSection("Trendek")
            GLPane {
                VStack(spacing: 0) {
                    ForEach(c.trends.indices, id: \.self) { i in
                        let t = c.trends[i]
                        if i > 0 { GLDivider(inset: 0) }
                        GLTrendRow(title: t.title, value: t.value, unit: t.unit,
                                   status: t.status.map { ($0.text, $0.color, $0.icon) },
                                   series: t.series, band: t.band, accessibility: t.accessibility)
                            .padding(.vertical, 12)
                    }
                }
            }
        }
    }
}
