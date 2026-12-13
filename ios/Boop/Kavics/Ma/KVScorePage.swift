import SwiftUI
import BoopCore
import BoopDesign

/// One score page in the Kavics look (`mezo-r36n9.435`): the big inlaid ring the tapped dial zooms into, the
/// explanation, the contributing values, the day's part of the arc and the trends against the person's own usual band.
/// Same data as `ScoreDetailPage`: `ScoreDetailContent` builds it, this view only draws it.
struct KVScorePage: View {
    let kind: ScoreKind
    let onBack: () -> Void
    let onChat: () -> Void

    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var info = false
    @State private var position = ScrollPosition(edge: .top)

    private var brief: Brief? { morning?.brief }
    private var content: ScoreDetailContent { ScoreDetailContent(kind: kind, brief: brief, vitals: vitals?.readings ?? [:],
                                                                 vitalsUnavailable: vitals?.unavailable ?? true) }
    private var hue: KVHue { kind.kvMaHue }

    var body: some View {
        let c = content
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                hero(c).padding(.top, KV.s8).kvArrive(0)
                VStack(alignment: .leading, spacing: 0) { sections(c) }
            }
            .padding(.horizontal, KV.margin)
            .padding(.bottom, KV.s40)
        }
        .scrollIndicators(.hidden)
        .scrollPosition($position)
        .safeAreaInset(edge: .top, spacing: 0) { navRow }
        #if DEBUG
        // simulator review: `-previewScroll N` opens the page scrolled by N points
        .task {
            let y = UserDefaults.standard.double(forKey: "previewScroll")
            guard y > 0 else { return }
            try? await Task.sleep(for: .milliseconds(900))
            position.scrollTo(y: y)
        }
        #endif
        .kvGround()
        .task { await vitals?.load() }
        .sheet(isPresented: $info) { KVScoreInfo(kind: kind).kvSheetStyle() }
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: Navigation row

    private var navRow: some View {
        HStack(spacing: 12) {
            KVRoundButton(symbol: "chevron.left", label: "Vissza", size: 40, action: onBack)
            Text(kind.title).font(KVType.headline).foregroundStyle(KV.ink).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            KVRoundButton(symbol: "info.circle", label: "Mit jelent ez a pontszám?", size: 40) { info = true }
        }
        .padding(.horizontal, KV.margin)
        .frame(height: 54)
        .background { KV.ground.ignoresSafeArea(edges: .top) }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    // MARK: Hero

    private func hero(_ c: ScoreDetailContent) -> some View {
        let ring = c.ring
        return VStack(spacing: KV.s12) {
            ZStack {
                KVRing(value: ring.fraction, hue: hue, size: 168, line: 16) {
                    VStack(spacing: 2) {
                        Text(ring.percent.map { "\($0)" } ?? "–").font(KVType.numXL).foregroundStyle(KV.ink)
                            .contentTransition(.numericText())
                        if ring.percent != nil { Text("%").font(KVType.callout).foregroundStyle(KV.ink3) }
                    }
                }
                if let band = ring.band {
                    // the Terhelés target band, drawn just outside the ring
                    Circle().trim(from: CGFloat(max(band.lowerBound, 0)) / 100, to: CGFloat(min(band.upperBound, 100)) / 100)
                        .stroke(hue.ink.opacity(0.55), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: 168 + 16, height: 168 + 16)
                        .accessibilityHidden(true)
                }
            }
            .frame(width: 168 + 24, height: 168 + 24)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(ring.accessibility)
            if ring.percent == nil {
                Text("Nincs mai adat").font(KVType.bodyStrong).foregroundStyle(KV.ink3)
            } else if !c.heroWord.isEmpty {
                Text(c.heroWord).font(KVType.title).foregroundStyle(KV.ink).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if ring.over { Text("A 100 % fölött jársz.").font(KVType.callout).foregroundStyle(hue.ink) }
            if !c.baseline.isEmpty {
                Text(c.baseline).font(KVType.callout).foregroundStyle(KV.ink2).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, KV.s20).padding(.horizontal, KV.s16)
        .frame(maxWidth: .infinity)
        .kvRaised(tint: hue.tint)
    }

    // MARK: Sections

    /// The sections that are there, numbered as they come.
    @ViewBuilder private func sections(_ c: ScoreDetailContent) -> some View {
        let order = layout(c)
        ForEach(Array(order.enumerated()), id: \.element) { i, s in
            section(s, c, number: i + 1).kvArrive(i + 1)
        }
    }

    private enum Part: Hashable { case values, why, sum, reading, arc, trends }

    private func layout(_ c: ScoreDetailContent) -> [Part] {
        var out: [Part] = []
        if !c.values.isEmpty || c.week != nil { out.append(.values) }
        if let b = c.breakdown {
            _ = b
            if c.whyNoData != nil { out.append(.why) }
            out.append(.sum)
            if c.reading != nil { out.append(.reading) }
        } else {
            if c.reading != nil { out.append(.reading) }
            if c.whyNoData != nil { out.append(.why) }
        }
        if !c.timeline.isEmpty { out.append(.arc) }
        if !c.trends.isEmpty { out.append(.trends) }
        return out
    }

    @ViewBuilder private func section(_ s: Part, _ c: ScoreDetailContent, number: Int) -> some View {
        switch s {
        case .values:
            KVMaSection(index: number, title: "ÉRTÉKEK") { values(c) }
        case .why:
            if let why = c.whyNoData {
                KVMaSection(index: number, title: "MIÉRT NINCS ADAT?") { whyCard(why) }
            }
        case .sum:
            if let b = c.breakdown {
                KVMaSection(index: number, title: "MIBŐL JÖTT ÖSSZE", trailing: {
                    Text("\(b.possibleSignals) adatból \(b.usedSignals)").font(KVType.caption).foregroundStyle(KV.ink3)
                }, content: { sum(b, score: c.ring.percent) })
            }
        case .reading:
            if let r = c.reading {
                KVMaSection(index: number, title: "ATLAS OLVASATA") { reading(r) }
            }
        case .arc:
            KVMaSection(index: number, title: "A NAP ÍVE") { KVMaArc(entries: c.timeline, brief: brief) }
        case .trends:
            KVMaSection(index: number, title: "TRENDEK") {
                VStack(spacing: KV.s12) {
                    ForEach(c.trends.indices, id: \.self) { trend(c.trends[$0]) }
                }
            }
        }
    }

    // MARK: Values

    @ViewBuilder private func values(_ c: ScoreDetailContent) -> some View {
        let stacked = typeSize.isAccessibilitySize
        VStack(spacing: KV.s12) {
            if let b = c.breakdown, let warning = b.warning { warningCard(warning) }
            (stacked ? AnyLayout(VStackLayout(spacing: KV.s12)) : AnyLayout(HStackLayout(alignment: .top, spacing: KV.s12))) {
                ForEach(c.values.indices, id: \.self) { valueTile(c.values[$0]) }
            }
            .fixedSize(horizontal: false, vertical: !stacked)
            if let week = c.week { valueTile(week) }
        }
    }

    private func tone(_ color: Color) -> Color {
        if color == VK.worse { return KVHue.brick.ink }
        if color == VK.better { return KVHue.sage.ink }
        return KV.ink2
    }

    private func valueTile(_ v: ScoreDetailContent.Value) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: v.icon).font(.system(size: 15, weight: .regular)).foregroundStyle(hue.ink)
                    .accessibilityHidden(true)
                Text(v.title).font(KVType.callout).foregroundStyle(KV.ink2).lineLimit(2).minimumScaleFactor(0.8)
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(v.value ?? "–").font(KVType.numL).foregroundStyle(v.value == nil ? KV.ink3 : KV.ink)
                    .lineLimit(1).minimumScaleFactor(0.6)
                if !v.unit.isEmpty { Text(v.unit).font(KVType.callout).foregroundStyle(KV.ink3) }
            }
            if let delta = v.delta {
                Text(delta).font(KVType.caption).foregroundStyle(tone(v.deltaColor)).fixedSize(horizontal: false, vertical: true)
            }
            Text(v.note).font(KVType.caption).foregroundStyle(KV.ink3).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(KV.s16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .kvFlat(radius: KV.rTile, tint: hue.tint)
        .accessibilityElement(children: .combine)
    }

    private func warningCard(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.circle").font(.system(size: 18, weight: .regular))
                .foregroundStyle(KVHue.brick.ink).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Több jel egyszerre").font(KVType.bodyStrong).foregroundStyle(KV.ink)
                Text(text).font(KVType.callout).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(KV.s16).frame(maxWidth: .infinity, alignment: .leading)
        .kvFlat(radius: KV.rTile, tint: KVHue.brick.tint)
        .accessibilityElement(children: .combine)
    }

    private func whyCard(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "questionmark.circle").font(.system(size: 18, weight: .regular))
                .foregroundStyle(hue.ink).accessibilityHidden(true)
            Text(text).font(KVType.body).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(KV.s16).frame(maxWidth: .infinity, alignment: .leading)
        .kvFlat(radius: KV.rTile, tint: hue.tint)
        .accessibilityElement(children: .combine)
    }

    // MARK: Regeneráció's sum

    /// Every signal's points, read as a sum from 70 to the score. A missing signal is a pale row that says what is missing.
    private func sum(_ b: Brief.Regeneracio, score: Int?) -> some View {
        let top = max(b.contributors.compactMap { $0.points.map(abs) }.max() ?? 1, 1)
        return VStack(spacing: 0) {
            ForEach(Array(b.contributors.enumerated()), id: \.element.id) { i, c in
                if i > 0 { KVHair() }
                contributor(c, top: top)
            }
            if let score {
                KVHair()
                HStack(alignment: .firstTextBaseline) {
                    Text("70-ről indul, ez egy átlagos jó nap").font(KVType.caption).foregroundStyle(KV.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Text("= \(score)").font(KVType.numM).foregroundStyle(KV.ink).fixedSize()
                }
                .padding(.vertical, KV.s12)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("70-ről indul, ez egy átlagos jó nap. Összesen \(score).")
            }
        }
        .padding(.horizontal, KV.s16).padding(.vertical, KV.s4)
        .frame(maxWidth: .infinity)
        .kvFlat(radius: KV.rCard, tint: KV.surfaceLo)
    }

    private func contributor(_ c: Brief.Regeneracio.Contributor, top: Int) -> some View {
        let points = c.points ?? 0
        let stacked = typeSize.isAccessibilitySize
        let lead = VStack(alignment: .leading, spacing: 5) {
            Text(c.label).font(KVType.bodyStrong).foregroundStyle(c.points == nil ? KV.ink2 : KV.ink)
            Text(c.detail).font(KVType.caption).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
            KVTrack(value: c.points == nil ? nil : Double(abs(points)) / Double(top),
                    hue: points < 0 ? .brick : .sage, height: 6)
        }
        let value = Text(RegeneracioSumCard.pointsText(c.points)).font(KVType.numM).monospacedDigit()
            .foregroundStyle(c.points == nil ? KV.ink3 : points > 0 ? KVHue.sage.ink : points < 0 ? KVHue.brick.ink : KV.ink2)
            .fixedSize()
        return (stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))) {
            lead
            if !stacked { Spacer(minLength: 8) }
            value
        }
        .padding(.vertical, KV.s12)
        .opacity(c.points == nil ? 0.7 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(c.spoken)
    }

    // MARK: Reading

    private func reading(_ r: ScoreDetailContent.Reading) -> some View {
        KVCardButton(action: onChat) {
            VStack(alignment: .leading, spacing: KV.s8) {
                HStack(spacing: 8) {
                    KVAtlasMark(size: 20)
                    Text("Atlas" + (brief.map { " · " + maClock($0.generatedAt) } ?? "")).kvLabel(KV.ink2)
                }
                Text(r.title).font(KVType.headline).foregroundStyle(KV.ink).multilineTextAlignment(.leading)
                Text(r.text).font(KVType.body).lineSpacing(3).foregroundStyle(KV.ink2)
                    .multilineTextAlignment(.leading).lineLimit(8).fixedSize(horizontal: false, vertical: true)
            }
            .padding(KV.s20)
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
    }

    // MARK: Trends

    private func trend(_ t: ScoreDetailContent.Trend) -> some View {
        VStack(alignment: .leading, spacing: KV.s12) {
            HStack(spacing: 8) {
                Image(systemName: t.icon).font(.system(size: 15, weight: .regular)).foregroundStyle(hue.ink)
                Text(t.title).font(KVType.callout).foregroundStyle(KV.ink2)
                Spacer(minLength: 8)
                if let s = t.status {
                    HStack(spacing: 4) {
                        Image(systemName: s.icon).font(.system(size: 11, weight: .semibold))
                        Text(s.text).font(KVType.caption)
                    }
                    .foregroundStyle(tone(s.color))
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(t.value ?? "–").font(KVType.numL).foregroundStyle(t.value == nil ? KV.ink3 : KV.ink)
                if !t.unit.isEmpty { Text(t.unit).font(KVType.callout).foregroundStyle(KV.ink3) }
            }
            KVSparkline(values: t.series, band: t.band, hue: kind.kvMaHue).frame(height: 56)
        }
        .padding(KV.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kvFlat(radius: KV.rCard, tint: KV.surfaceLo)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(t.accessibility)
    }
}

/// What each score means, in the owner's words (the ⓘ button) — the old sheet's text.
private struct KVScoreInfo: View {
    let kind: ScoreKind

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Mit jelent?").kvLabel(kind.kvMaHue.ink)
                Text(kind.title).font(KVType.title).foregroundStyle(KV.ink).accessibilityAddTraits(.isHeader)
                Text(text).font(KVType.body).lineSpacing(4).foregroundStyle(KV.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(KV.s20).padding(.top, KV.s8)
        }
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
