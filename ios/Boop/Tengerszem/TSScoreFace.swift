import SwiftUI
import BoopCore
import BoopDesign

/// The Tengerszem face of a score page (Regeneráció, Terhelés, Alvás) — the detail a Ma tarn zooms into.
///
/// The page wears its domain's weather (recovery the sage dawn, load the slate granite, sleep the blue hour), the
/// tarn sits in one mist pane over the lake with the baseline under it, and below it: the two values (and the week)
/// as one group of facts, Atlas's reading in serif with the way into the chat, the score's part of the day, and the
/// trends as ridges against your own usual band. Everything it shows comes from the host's `ScoreDetailContent`;
/// the host keeps the info sheet, the vitals load and the zoom.
extension ScoreDetailPage {
    var tsWeather: TSWeather {
        switch kind {
        case .regeneracio: .ma
        case .terheles: .edzes
        case .alvas: .naplo
        }
    }

    func tsFace(_ c: ScoreDetailContent) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TS.gapL) {
                tsHero(c)
                VStack(alignment: .leading, spacing: TS.gapL) {
                    if !c.values.isEmpty || c.week != nil { tsValues(c) }
                    if let b = c.breakdown {
                        if let warning = b.warning { RegeneracioWarningCard(text: warning) }
                        if let why = c.whyNoData { tsWhy(why) }
                        RegeneracioSumCard(breakdown: b, score: c.ring.percent, hue: c.hue)
                    }
                    if let reading = c.reading { tsReading(reading) }
                    if c.breakdown == nil, let why = c.whyNoData { tsWhy(why) }
                    if !c.timeline.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            TSSectionHead("A nap", note: "ami ebbe a pontszámba számít")
                            MaTimeline(entries: c.timeline, brief: brief)
                        }
                    }
                    if !c.trends.isEmpty { tsTrends(c) }
                }
                .padding(.horizontal, TS.margin)
            }
            .padding(.bottom, 60)
        }
        .scrollIndicators(.hidden)
        .background(TS.ground.ignoresSafeArea())
        .overlay(alignment: .top) {
            HStack {
                TSIconButton("chevron.left", label: "Vissza", action: onBack)
                Spacer()
                TSIconButton("info.circle", label: "Mit jelent ez a pontszám?") { info = true }
            }
            .padding(.horizontal, TS.margin)
            .padding(.top, 4)
        }
    }

    // MARK: the glance: the tarn over the lake

    private func tsHero(_ c: ScoreDetailContent) -> some View {
        VStack(spacing: 18) {
            VStack(spacing: 4) {
                Text(kind.title).font(TSType.pageTitle).foregroundStyle(TS.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("Ma · \(maShortDate(Date()))").font(TSType.label).foregroundStyle(TS.ink2)
            }
            .padding(.top, 58)   // under the floating back and info pebbles
            TSMistPane(padding: 22) {
                VStack(spacing: 14) {
                    // under the look the kit's dial is the tarn gauge (band = a ring of mist, over 100 % = an outer ring)
                    VKDialRing(value: c.ring.percent.map(Double.init), word: c.heroWord.isEmpty ? nil : c.heroWord,
                               hue: c.ring.dialHue, band: c.ring.dialBand, state: c.ring.dialState, size: 210,
                               valueText: c.ring.dialText, accessibilityName: kind.title, over: c.ring.over)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel(c.ring.accessibility)
                    if c.ring.percent == nil {
                        Text("Nincs mai adat").font(TSType.labelStrong).foregroundStyle(TS.ink2)
                    }
                    if !c.baseline.isEmpty {
                        Text(c.baseline).font(TSType.body).foregroundStyle(TS.ink2)
                            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, TS.margin)
        }
        .frame(maxWidth: .infinity)
        .background(alignment: .top) {
            TSPlate(tsWeather)
                .frame(height: 560)
                .offset(y: -180)   // reaches up under the status bar
                .allowsHitTesting(false)
        }
    }

    // MARK: the values, as one group of facts

    private func tsValues(_ c: ScoreDetailContent) -> some View {
        TSCard {
            VStack(alignment: .leading, spacing: 16) {
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 16) {
                        ForEach(c.values.indices, id: \.self) { i in tsValue(c.values[i]) }
                    }
                } else {
                    HStack(alignment: .top, spacing: 16) {
                        ForEach(c.values.indices, id: \.self) { i in
                            if i > 0 { Rectangle().fill(TS.hairline).frame(width: 1) }
                            tsValue(c.values[i])
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                if let week = c.week {
                    TSWaterline()
                    tsValue(week)
                }
            }
        }
    }

    private func tsValue(_ v: ScoreDetailContent.Value) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(v.title).tsEyebrow()
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(v.value ?? "–").font(TSType.number).foregroundStyle(v.value == nil ? TS.ink3 : TS.ink)
                    .contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.6)
                Text(v.unit).font(TSType.label).foregroundStyle(TS.ink2)
            }
            if let delta = v.delta {
                Text(delta).font(TSType.labelStrong).foregroundStyle(v.deltaColor)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(v.note).font(TSType.small).foregroundStyle(TS.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: Atlas's reading

    private func tsReading(_ r: ScoreDetailContent.Reading) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(r.title).font(TSType.section).foregroundStyle(TS.ink).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                if let brief { Text(maClock(brief.generatedAt)).font(TSType.small).foregroundStyle(TS.ink2) }
            }
            TSAtlasNote(r.text)
            TSButton("Beszéljük meg", kind: .secondary, icon: "bubble.left", wide: false, action: onChat)
                .accessibilityHint("Megnyitja a beszélgetést Atlasszal erről a pontszámról")
        }
    }

    private func tsWhy(_ text: String) -> some View {
        TSCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Miért nincs adat?").tsEyebrow()
                Text(text).font(TSType.body).foregroundStyle(TS.ink).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: trends, as ridges against the usual band

    private func tsTrends(_ c: ScoreDetailContent) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            TSSectionHead("Trendek", note: "a saját szokásos sávodhoz képest")
            ForEach(c.trends.indices, id: \.self) { i in
                let t = c.trends[i]
                if i > 0 { TSWaterline() }
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(t.title).font(TSType.bodyStrong).foregroundStyle(TS.ink)
                        Spacer(minLength: 8)
                        Text(t.value ?? "–").font(TSType.numberS).foregroundStyle(t.value == nil ? TS.ink3 : TS.ink)
                        Text(t.unit).font(TSType.small).foregroundStyle(TS.ink2)
                    }
                    if let s = t.status {
                        Label(s.text, systemImage: s.icon).font(TSType.labelStrong).foregroundStyle(s.color)
                    }
                    TSRidge(t.series, tint: c.hue.strong, band: t.band, highlight: t.series.lastIndex { $0 != nil },
                            height: 84) { j in
                        t.series[j].map { "\(tsNumber($0)) \(t.unit)" } ?? "nincs adat"
                    }
                    .accessibilityLabel(t.accessibility)
                }
            }
        }
    }

    private func tsNumber(_ v: Double) -> String {
        let s = abs(v) < 10 && v.rounded() != v ? String(format: "%.1f", v) : String(Int(v.rounded()))
        return s.replacingOccurrences(of: ".", with: ",")
    }
}
