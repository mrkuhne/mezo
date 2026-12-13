import SwiftUI
import BoopCore
import BoopDesign

/// ATLAS · Porcelán — a score's detail page (Regeneráció, Terhelés, Alvás), the representative Ma detail. Same content
/// as the shipping `ScoreDetailPage` (`ScoreDetailContent`), new face: a one-row sub-page header (back · wordmark ·
/// info), the dial on the plinth, the values as pressed-in wells (they are read, not tapped), Atlas's reading, the
/// sum of signals, the score's part of the timeline and the trends against the usual band.
struct PScoreDetailPage: View {
    let kind: ScoreKind
    let onBack: () -> Void
    let onChat: () -> Void

    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var info = false

    private var brief: Brief? { morning?.brief }
    private var content: ScoreDetailContent {
        ScoreDetailContent(kind: kind, brief: brief, vitals: vitals?.readings ?? [:], vitalsUnavailable: vitals?.unavailable ?? true)
    }
    private var hue: PCHue { content.ring.pcHue }
    private var lean: PCLean { kind == .terheles ? .warm : .cool }

    var body: some View {
        let c = content
        ScrollView {
            VStack(alignment: .leading, spacing: PC.groupGap) {
                hero(c)
                values(c)
                if let b = c.breakdown {
                    if let warning = b.warning { warningWell(warning) }
                    if let why = c.whyNoData { whyWell(why) }
                    sumGroup(b, score: c.ring.percent)
                }
                if let reading = c.reading {
                    PCAtlasNote(title: reading.title, text: reading.text, stamp: brief.map { "ma \(maClock($0.generatedAt))" },
                                door: "Beszéljük meg", onOpen: onChat)
                }
                if c.breakdown == nil, let why = c.whyNoData { whyWell(why) }
                if !c.timeline.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        PCGroupHead("A napod", line: "Ami ehhez a pontszámhoz tartozik")
                        PMaTimeline(entries: c.timeline, brief: brief)
                    }
                }
                if !c.trends.isEmpty { trends(c.trends) }
            }
            .padding(.horizontal, PC.margin)
            .padding(.top, 6)
            .padding(.bottom, 60)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack(spacing: 8) {
                PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onBack)
                Spacer(minLength: 8)
                PCWordmark(compact: true)
                Spacer(minLength: 8)
                PCRoundButton("info", label: "Mit jelent ez a pontszám?", size: 40) { info = true }
            }
            .frame(height: 48)
            .padding(.horizontal, PC.margin - 4)
            .padding(.bottom, 4)
        }
        .background { PCGround(lean: lean) }
        .task { await vitals?.load() }
        .sheet(isPresented: $info) {
            ScoreInfoSheet(kind: kind).vkSheetStyle()
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: - Hero: the dial on the plinth

    private func hero(_ c: ScoreDetailContent) -> some View {
        VStack(spacing: 12) {
            Text(kind.title).font(PCFont.group).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
            ZStack(alignment: .bottom) {
                Ellipse().fill(PC.shade(0.10)).frame(width: 210, height: 26).blur(radius: 8).offset(y: 14)
                    .accessibilityHidden(true)
                PCDial(value: c.ring.percent.map(Double.init), hue: hue, band: c.ring.pcBand, size: 200,
                       valueText: c.ring.percent.map { "\($0)" }, over: c.ring.over, accessibilityName: kind.title)
            }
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
        .accessibilityElement(children: .combine)
    }

    // MARK: - Values: read-only wells

    @ViewBuilder private func values(_ c: ScoreDetailContent) -> some View {
        let all = c.values + (c.week.map { [$0] } ?? [])
        let columns = typeSize.isAccessibilitySize ? [GridItem(.flexible())]
            : [GridItem(.flexible(), spacing: PC.gap), GridItem(.flexible(), spacing: PC.gap)]
        LazyVGrid(columns: columns, alignment: .leading, spacing: PC.gap) {
            ForEach(all.indices, id: \.self) { i in valueWell(all[i]) }
        }
    }

    private func valueWell(_ v: ScoreDetailContent.Value) -> some View {
        PCWell(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    PCGlyphSeat(v.icon, hue: hue, size: 30)
                    Text(v.title).font(PCFont.label).foregroundStyle(PC.ink2).lineLimit(2).minimumScaleFactor(0.8)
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
            PCGroupHead("Miből jött össze", line: "\(b.possibleSignals) adatból \(b.usedSignals)")
            PCTray {
                VStack(spacing: 0) {
                    ForEach(Array(b.contributors.enumerated()), id: \.element.id) { i, c in
                        if i > 0 { PCRule() }
                        sumRow(c)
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

    private func sumRow(_ c: Brief.Regeneracio.Contributor) -> some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 12))
        let points = c.points ?? 0
        return layout {
            PCGlyphSeat(Self.symbol(c.key), hue: c.points == nil ? .neutral : hue, size: 36)
                .opacity(c.points == nil ? 0.55 : 1)
            VStack(alignment: .leading, spacing: 3) {
                Text(c.label).font(PCFont.bodyStrong).foregroundStyle(c.points == nil ? PC.ink2 : PC.ink)
                Text(c.detail).font(.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            if !stacked { Spacer(minLength: 8) }
            Text(RegeneracioSumCard.pointsText(c.points))
                .font(PCFont.number(22, .semibold, relativeTo: .title2)).fixedSize()
                .foregroundStyle(c.points == nil ? PC.ink3 : points > 0 ? PC.better : points < 0 ? PC.worse : PC.ink2)
        }
        .padding(.horizontal, 18).padding(.vertical, 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(c.spoken)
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
                        Label(s.text, systemImage: s.icon).font(.caption.weight(.semibold)).foregroundStyle(s.color)
                            .labelStyle(.titleAndIcon).lineLimit(1).minimumScaleFactor(0.8)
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

private struct PTrendItem: Identifiable { let index: Int; var id: Int { index } }
