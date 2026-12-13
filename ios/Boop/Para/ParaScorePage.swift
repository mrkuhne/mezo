import SwiftUI
import BoopCore
import BoopDesign

/// **A score's own page in the mist** (Terhelés · Regeneráció · Alvás): the dial grown from Ma's small one, the
/// values behind it, Atlas's reading, the score's part of the day and its trends against your own usual band.
/// Content and wording come from `ScoreDetailContent`, the same as `ScoreDetailPage`.
struct ParaScorePage: View {
    let kind: ScoreKind
    let onBack: () -> Void
    let onChat: () -> Void

    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var info = false
    @State private var open: Set<Int> = []

    private var brief: Brief? { morning?.brief }
    private var content: ScoreDetailContent {
        ScoreDetailContent(kind: kind, brief: brief, vitals: vitals?.readings ?? [:], vitalsUnavailable: vitals?.unavailable ?? true)
    }
    private var tone: PRTone { switch kind { case .terheles: .edzes; case .regeneracio: .test; case .alvas: .naplo } }
    private var hue: Color { switch kind { case .terheles: PR.terheles; case .regeneracio: PR.regeneracio; case .alvas: PR.alvas } }
    private var symbol: String { switch kind { case .terheles: "bolt.fill"; case .regeneracio: "leaf.fill"; case .alvas: "moon.fill" } }

    var body: some View {
        let c = content
        PRSubPage(tone: tone, title: kind.title, line: "Ma · \(maShortDate(Date()))", onBack: onBack,
                  controls: { PRRoundButton("info", label: "Mit jelent ez a pontszám?", size: 38) { info = true } }) {
            dial(c).prArrive(0)
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: PR.gap)) : AnyLayout(HStackLayout(alignment: .top, spacing: PR.gap))
            layout { ForEach(c.values.indices, id: \.self) { value(c.values[$0], stretch: true) } }
                .fixedSize(horizontal: false, vertical: true).prArrive(1)
            if let week = c.week { value(week, stretch: false) }
            if let b = c.breakdown {
                if let warning = b.warning { RegeneracioWarningCard(text: warning) }
                if let why = c.whyNoData { why_(why) }
                RegeneracioSumCard(breakdown: b, score: c.ring.percent, hue: c.hue)
            }
            if let reading = c.reading {
                ParaMaMessage(title: reading.title, text: reading.text, time: brief.map { maClock($0.generatedAt) }, lines: 8, onOpen: onChat)
            }
            if c.breakdown == nil, let why = c.whyNoData { why_(why) }
            if !c.timeline.isEmpty { ParaMaTimeline(entries: c.timeline, brief: brief) }
            if !c.trends.isEmpty {
                PRSectionTitle("Trendek")
                PRTile(.glass, padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(c.trends.indices, id: \.self) { i in
                            if i > 0 { PRDivider().padding(.horizontal, PR.pad) }
                            trend(c.trends[i], index: i)
                        }
                    }
                }
            }
        }
        .task { await vitals?.load() }
        .sheet(isPresented: $info) { ScoreInfoSheet(kind: kind).vkSheetStyle() }
    }

    private func dial(_ c: ScoreDetailContent) -> some View {
        PRTile(.thin) {
            VStack(spacing: 12) {
                PRTileTitle(kind.title, trailing: "ma, \(maShortDate(Date()))")
                ZStack(alignment: .bottom) {
                    PRDial(value: c.ring.percent.map { min(Double($0) / 100, 1) }, hue: hue,
                           band: c.ring.band.map { Double(min(max($0.lowerBound, 0), 100)) / 100...Double(min(max($0.upperBound, $0.lowerBound), 100)) / 100 }) {
                        Image(systemName: symbol).font(.system(size: 18, weight: .semibold)).foregroundStyle(tone.accentInk)
                    }
                    VStack(spacing: 0) {
                        if let p = c.ring.percent {
                            PRValue("\(p)", unit: c.ring.over ? "100 fölött" : nil, font: .prDisplay)
                        } else {
                            Text("Nincs mai adat").font(.prHeadline).foregroundStyle(PR.ink2).padding(.bottom, 18)
                        }
                    }
                    .padding(.bottom, 2)
                }
                .frame(height: 196).frame(maxWidth: 400).frame(maxWidth: .infinity)
                if !c.heroWord.isEmpty { Text(c.heroWord).font(.prHeadline).foregroundStyle(PR.ink) }
                if !c.baseline.isEmpty {
                    Text(c.baseline).font(.prBody).foregroundStyle(PR.ink2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                }
                if c.ring.band != nil {
                    Text("A széles ív a mai célsávod.").font(.prCaption).foregroundStyle(PR.ink3)
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(c.ring.accessibility + (c.baseline.isEmpty ? "" : ". " + c.baseline))
        }
    }

    private func value(_ v: ScoreDetailContent.Value, stretch: Bool) -> some View {
        PRTile(.glass, padding: 16, stretch: stretch) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: v.icon).font(.system(size: 13, weight: .medium)).foregroundStyle(PR.ink2).accessibilityHidden(true)
                    Text(v.title).font(.prLabel).foregroundStyle(PR.ink3).lineLimit(2).minimumScaleFactor(0.8)
                }
                PRValue(v.value ?? "–", unit: v.unit, font: .prNumberSmall).opacity(v.value == nil ? 0.6 : 1)
                if let delta = v.delta {
                    Text(delta).font(.prCaption).foregroundStyle(Para.status(v.deltaColor) == PR.ink3 ? PR.ink2 : Para.status(v.deltaColor))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(v.note).font(.prCaption).foregroundStyle(PR.ink3).fixedSize(horizontal: false, vertical: true)
                if stretch { Spacer(minLength: 0) }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func why_(_ text: String) -> some View {
        PRTile(.glass) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "questionmark.circle").font(.system(size: 16)).foregroundStyle(PR.warn).accessibilityHidden(true)
                    Text("Miért nincs adat?").font(.prHeadline).foregroundStyle(PR.ink)
                }
                Text(text).font(.prBody).foregroundStyle(PR.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func trend(_ t: ScoreDetailContent.Trend, index i: Int) -> some View {
        let isOpen = open.contains(i)
        let hasSeries = t.series.compactMap { $0 }.count > 1
        return Button {
            guard hasSeries else { return }
            withAnimation(reduce ? PRMotion.still : PRMotion.component) { if isOpen { open.remove(i) } else { open.insert(i) } }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: t.icon).font(.system(size: 15, weight: .medium)).foregroundStyle(PR.ink2).frame(width: 22).accessibilityHidden(true)
                    Text(t.title).font(.prBody).foregroundStyle(PR.ink).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    if let v = t.value { PRValue(v, unit: t.unit, font: .pr(22, .regular, relativeTo: .title3)) }
                }
                HStack(spacing: 10) {
                    if let st = t.status { ParaStatus(text: st.text, color: Para.status(st.color), icon: st.icon).padding(.leading, 32) }
                    Spacer(minLength: 8)
                    if hasSeries, !isOpen { PRMistChart(values: t.series, hue: hue).frame(width: 84, height: 24) }
                    if hasSeries {
                        Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(PR.ink3)
                            .rotationEffect(.degrees(isOpen ? 180 : 0))
                    }
                }
                if isOpen {
                    PRMistChart(values: t.series, hue: hue, band: t.band).frame(height: 120).padding(.top, 2)
                        .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
                    if t.band != nil { Text("A halvány sáv a saját szokásos tartományod.").font(.prCaption).foregroundStyle(PR.ink3) }
                }
            }
            .padding(.horizontal, PR.pad).padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        }
        .buttonStyle(PRPressStyle(scale: 0.985))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(t.accessibility)
        .accessibilityHint(hasSeries ? (isOpen ? "Bezárja a grafikont" : "Megnyitja a grafikont") : "")
        .accessibilityRemoveTraits(hasSeries ? [] : .isButton)
    }
}
