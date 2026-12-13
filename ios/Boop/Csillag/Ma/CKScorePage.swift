import SwiftUI
import BoopCore
import BoopDesign

/// **A daily score opened up** (Ma → Terhelés / Regeneráció / Alvás) in the Csillagkép look (`mezo-r36n9.436`): the
/// representative detail page of Ma. The same content as the shipped `ScoreDetailPage` — it reads the one
/// `ScoreDetailContent` builder — drawn as one instrument: the orbit, the values that feed it, what it is made of
/// (Regeneráció: every signal as a step up or down from the 70 baseline), Atlas' reading, the day's stations and the
/// trends against your usual band.
struct CKScorePage: View {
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
        let hue = kind.ckHue
        ScrollView {
            VStack(alignment: .leading, spacing: CK.section) {
                hero(c, hue: hue)
                values(c, hue: hue)
                if let b = c.breakdown {
                    if let warning = b.warning {
                        CKNotice(.problem, title: "Több jel egyszerre", text: warning).padding(16).ckPanel()
                    }
                    if let text = c.whyNoData { self.why(text) }
                    CKScoreLedger(breakdown: b, score: c.ring.percent, hue: hue)
                }
                if let reading = c.reading { message(reading, hue: hue) }
                if c.breakdown == nil, let text = c.whyNoData { self.why(text) }
                if !c.timeline.isEmpty, let brief { CKMaTimeline(entries: c.timeline, brief: brief) }
                if !c.trends.isEmpty { trends(c.trends, hue: hue) }
            }
            .padding(.horizontal, CK.margin)
            .padding(.top, CK.hit + 18)
            .padding(.bottom, 60)
        }
        .scrollIndicators(.hidden)
        .background { CKSky(hue: hue, seed: 11) }
        .overlay(alignment: .top) {
            HStack {
                CKIconButton("chevron.left", label: "Vissza", action: onBack)
                Spacer()
                CKIconButton("info.circle", label: "Mit jelent ez a pontszám?") { info = true }
            }
            .padding(.horizontal, CK.margin - 6).padding(.top, 4)
        }
        .task { await vitals?.load() }
        .sheet(isPresented: $info) { ScoreInfoSheet(kind: kind).vkSheetStyle() }
    }

    // MARK: the instrument

    private func hero(_ c: ScoreDetailContent, hue: Color) -> some View {
        VStack(spacing: 14) {
            Text(kind.title).ckLabel(hue).accessibilityAddTraits(.isHeader)
            CKOrbit(value: c.ring.percent.map { Double($0) / 100 },
                    band: c.ring.dialBand.map { ($0.lowerBound / 100)...($0.upperBound / 100) }, hue: hue, line: 7) {
                VStack(spacing: 2) {
                    if let p = c.ring.percent {
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            Text("\(p)").font(.ckDisplay(68, .light, relativeTo: .largeTitle)).foregroundStyle(CK.ink)
                            Text("%").font(.title3).foregroundStyle(CK.ink2)
                        }
                    } else {
                        Text("–").font(.ckDisplay(60, .light, relativeTo: .largeTitle)).foregroundStyle(CK.ink3)
                        Text("Nincs mai adat").font(.footnote).foregroundStyle(CK.ink3)
                    }
                    if !c.heroWord.isEmpty {
                        Text(c.heroWord).font(.subheadline.weight(.medium)).foregroundStyle(hue)
                            .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
                            .frame(maxWidth: 150)
                    }
                }
            }
            .frame(width: 236, height: 236)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(c.ring.accessibility)
            if !c.baseline.isEmpty {
                Text(c.baseline).ckBody().multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            Text("Ma · \(maShortDate(Date()))").font(.ckFixed(12)).foregroundStyle(CK.ink3)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private func values(_ c: ScoreDetailContent, hue: Color) -> some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: CK.gap))
                                                  : AnyLayout(HStackLayout(alignment: .top, spacing: CK.gap))
        VStack(spacing: CK.gap) {
            layout {
                ForEach(c.values.indices, id: \.self) { i in CKScoreValue(value: c.values[i], hue: hue) }
            }
            .fixedSize(horizontal: false, vertical: true)
            if let week = c.week { CKScoreValue(value: week, hue: hue) }
        }
    }

    private func message(_ r: ScoreDetailContent.Reading, hue: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                CKAtlasMark(size: 13)
                Text("Atlas" + (brief.map { " · \(maClock($0.generatedAt))" } ?? "")).ckLabel(CK.ink2)
            }
            Text(r.title).font(.ckDisplay(24, .regular, relativeTo: .title2)).foregroundStyle(CK.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(r.text).ckBody().lineLimit(8).fixedSize(horizontal: false, vertical: true)
            Button("Kérdezz rá", action: onChat).buttonStyle(CKPrimaryButtonStyle(compact: true))
                .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
                .padding(.top, 2)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ckPanel(.lit, glow: hue)
    }

    private func why(_ text: String) -> some View {
        CKNotice(title: "Miért nincs adat?", text: text).padding(16).ckPanel()
    }

    private func trends(_ trends: [ScoreDetailContent.Trend], hue: Color) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            CKSectionHead("Trendek", detail: "a saját szokásodhoz mérve")
            VStack(spacing: 0) {
                ForEach(trends.indices, id: \.self) { i in
                    let t = trends[i]
                    if i > 0 { Rectangle().fill(CK.hairline).frame(height: 1).padding(.leading, 16) }
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(t.title).font(.body).foregroundStyle(CK.ink).lineLimit(1).minimumScaleFactor(0.8)
                            if let st = t.status { CKStatus(st.text, tone: ckStatusTone(icon: st.icon)) }
                        }
                        Spacer(minLength: 6)
                        if t.series.contains(where: { $0 != nil }) {
                            CKSpark(values: t.series, band: t.band, hue: hue, fill: false).frame(width: 84, height: 34)
                        }
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text(t.value ?? "–").font(.ckFixed(20)).foregroundStyle(t.value == nil ? CK.ink3 : CK.ink)
                            if t.value != nil, !t.unit.isEmpty { Text(t.unit).font(.caption).foregroundStyle(CK.ink3) }
                        }
                        .frame(minWidth: 62, alignment: .trailing)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 12)
                    .frame(minHeight: 64)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(t.accessibility)
                }
            }
            .ckPanel()
        }
    }
}

/// One value that feeds the score: name, the number, how it sits against your usual, the note.
private struct CKScoreValue: View {
    let value: ScoreDetailContent.Value
    let hue: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(value.title).ckLabel(CK.ink2).lineLimit(2).minimumScaleFactor(0.8)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value.value ?? "–").font(.ckDisplay(32, .light, relativeTo: .title)).foregroundStyle(value.value == nil ? CK.ink3 : CK.ink)
                    .lineLimit(1).minimumScaleFactor(0.6)
                if !value.unit.isEmpty { Text(value.unit).font(.subheadline).foregroundStyle(CK.ink3) }
            }
            if let delta = value.delta {
                Text(delta).font(.caption.weight(.medium)).foregroundStyle(ckSignal(value.deltaColor))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(value.note).font(.caption).foregroundStyle(CK.ink3).fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .ckPanel()
        .overlay(alignment: .topLeading) {
            Capsule().fill(hue).frame(width: 18, height: 2).padding(.leading, 16).shadow(color: hue.opacity(0.7), radius: 3)
        }
        .accessibilityElement(children: .combine)
    }
}

/// „Miből jött össze": the 70 baseline as a line, every signal a step up or down from it, the sum at the foot.
private struct CKScoreLedger: View {
    let breakdown: Brief.Regeneracio
    let score: Int?
    let hue: Color
    @Environment(\.dynamicTypeSize) private var typeSize

    private var widest: Int { max(breakdown.contributors.compactMap { $0.points.map(abs) }.max() ?? 1, 10) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            CKSectionHead("Miből jött össze", detail: "\(breakdown.possibleSignals) adatból \(breakdown.usedSignals)")
            VStack(spacing: 0) {
                ForEach(Array(breakdown.contributors.enumerated()), id: \.element.id) { i, c in
                    if i > 0 { Rectangle().fill(CK.hairline).frame(height: 1).padding(.leading, 16) }
                    row(c)
                }
                if let score {
                    Rectangle().fill(CK.hairline).frame(height: 1)
                    HStack(alignment: .firstTextBaseline) {
                        Text("70-ről indul, ez egy átlagos jó nap").font(.footnote).foregroundStyle(CK.ink3)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        Text("= \(score)").font(.ckFixed(22, .medium)).foregroundStyle(CK.ink).fixedSize()
                    }
                    .padding(.horizontal, 16).padding(.vertical, 14)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("70-ről indul, ez egy átlagos jó nap. Összesen \(score).")
                }
            }
            .ckPanel()
        }
    }

    private func row(_ c: Brief.Regeneracio.Contributor) -> some View {
        let points = c.points ?? 0
        let tone: Color = c.points == nil ? CK.ink3 : points > 0 ? CK.mint : points < 0 ? CK.rose : CK.ink2
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(c.label).font(.body.weight(.medium)).foregroundStyle(c.points == nil ? CK.ink2 : CK.ink)
                    Text(c.detail).font(.footnote).foregroundStyle(CK.ink2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Text(RegeneracioSumCard.pointsText(c.points)).font(.ckFixed(22, .medium)).foregroundStyle(tone).fixedSize()
            }
            if !typeSize.isAccessibilitySize {
                // the step from the 70 line: right is up, left is down, nothing drawn for a signal that took no part
                GeometryReader { geo in
                    let mid = geo.size.width / 2
                    let w = mid * CGFloat(abs(points)) / CGFloat(widest)
                    ZStack(alignment: .leading) {
                        Capsule().fill(CK.track).frame(height: 3)
                        Rectangle().fill(CK.ink3).frame(width: 1, height: 9).offset(x: mid)
                        if c.points != nil, points != 0 {
                            Capsule().fill(tone).frame(width: max(w, 3), height: 3)
                                .offset(x: points > 0 ? mid : mid - w)
                                .shadow(color: tone.opacity(0.6), radius: 3)
                        }
                    }
                    .frame(height: 9)
                }
                .frame(height: 9)
                .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(c.spoken)
    }
}

/// A shipped signal colour (better / worse / plain) in the Csillagkép data hues.
func ckSignal(_ c: Color) -> Color {
    c == VK.better ? CK.mint : c == VK.worse ? CK.rose : CK.ink2
}

/// A shipped status glyph in the Csillagkép status tones.
func ckStatusTone(icon: String) -> CKStatus.Tone {
    switch icon {
    case "checkmark.circle.fill", "arrow.up.circle.fill": .good
    case "exclamationmark.circle.fill", "exclamationmark.triangle.fill": .off
    case "clock": .learning
    default: .plain
    }
}
