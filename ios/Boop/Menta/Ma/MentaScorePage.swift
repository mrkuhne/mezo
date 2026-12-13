import SwiftUI
import BoopCore
import BoopDesign

/// **One daily score on its own page, in the Menta look** — Ma's redesigned detail page. Every number and sentence
/// comes from the same pure `ScoreDetailContent` the existing `ScoreDetailPage` draws (audit 01 §6), so nothing is
/// computed here: the ring and the verdict, the two (or three) values in the price-tag voice, Atlas's reading, what
/// the Regeneráció score is made of, the day's moments behind it, and the 30-day trends. Zooms out of its Ma tile.
struct MentaScorePage: View {
    let kind: ScoreKind
    let onBack: () -> Void
    let onChat: () -> Void

    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var info = false

    private var content: ScoreDetailContent {
        ScoreDetailContent(kind: kind, brief: morning?.brief, vitals: vitals?.readings ?? [:],
                           vitalsUnavailable: vitals?.unavailable ?? true)
    }

    private var ink: MTInk { switch kind { case .terheles: .peach; case .regeneracio: .leaf; case .alvas: .sky } }
    private var object: String { switch kind { case .terheles: "sneakers"; case .regeneracio: "heart"; case .alvas: "pillow" } }

    var body: some View {
        let c = content
        MTDetailPage(title: kind.title, tone: .ma, onBack: onBack) {
            MTRoundButton(symbol: "info", label: "Mit jelent ez a pontszám?") { info = true }
        } content: {
            VStack(alignment: .leading, spacing: MT.s5) {
                hero(c).mtAppear(0)
                values(c).mtAppear(1)
                if let w = c.week { valueTile(w).mtAppear(2) }
                if let b = c.breakdown {
                    if let warn = b.warning { MTProblem(kind: .notice, text: warn).mtAppear(3) }
                    breakdown(b, score: c.ring.percent).mtAppear(3)
                }
                if let why = c.whyNoData {
                    MTAtlasNote(eyebrow: "Miért nincs adat?", text: why).mtAppear(4)
                }
                if let r = c.reading {
                    MTAtlasNote(eyebrow: r.title, text: r.text, moreTitle: "Beszéljük meg", onMore: onChat).mtAppear(4)
                }
                if let brief = morning?.brief, !c.timeline.isEmpty {
                    MentaMaTimeline(entries: c.timeline, brief: brief).padding(.horizontal, -MT.margin).mtAppear(5)
                }
                if !c.trends.isEmpty {
                    MTSectionHead(title: "Trendek", line: "Az elmúlt hetek a saját sávodhoz mérve")
                    ForEach(Array(c.trends.enumerated()), id: \.offset) { i, t in trend(t).mtAppear(6 + i) }
                }
            }
            .mtMargin()
        }
        .task { await vitals?.load() }
        .sheet(isPresented: $info) { ScoreInfoSheet(kind: kind).vkSheetStyle() }
    }

    // MARK: blocks

    private func hero(_ c: ScoreDetailContent) -> some View {
        MTObjectSlab(object: object, objectSize: 118, lift: 30) {
            HStack(alignment: .center, spacing: MT.s5) {
                MTRing(progress: c.ring.fraction, ink: ink, width: 12) {
                    VStack(spacing: 0) {
                        Text(c.ring.percent.map(String.init) ?? "–").font(MT.price).foregroundStyle(MT.ink)
                            .monospacedDigit().contentTransition(.numericText())
                        if c.ring.percent != nil { Text("%").font(MT.label).foregroundStyle(MT.ink3) }
                    }
                }
                .frame(width: 132, height: 132)
                VStack(alignment: .leading, spacing: MT.s2) {
                    if let band = c.ring.band { MTChip(text: "cél \(band.lowerBound)–\(band.upperBound) %", ink: ink) }
                    if c.ring.over { MTChip(text: "a cél felett", ink: .peach, symbol: "arrow.up.right") }
                    Text(c.heroWord.isEmpty ? (c.ring.percent == nil ? "Nincs mai adat" : c.ring.caption) : c.heroWord)
                        .font(MT.head).foregroundStyle(MT.ink).fixedSize(horizontal: false, vertical: true)
                    if !c.baseline.isEmpty {
                        Text(c.baseline).font(MT.caption).foregroundStyle(MT.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.trailing, 36)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(c.ring.accessibility)
    }

    @ViewBuilder private func values(_ c: ScoreDetailContent) -> some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: MT.s3) { ForEach(Array(c.values.enumerated()), id: \.offset) { _, v in valueTile(v) } }
        } else {
            HStack(alignment: .top, spacing: MT.s3) { ForEach(Array(c.values.enumerated()), id: \.offset) { _, v in valueTile(v) } }
        }
    }

    private func valueTile(_ v: ScoreDetailContent.Value) -> some View {
        MTMetricTile(label: v.title, value: v.value, unit: v.unit, ink: ink) {
            VStack(alignment: .leading, spacing: 4) {
                if let d = v.delta { MTChip(text: d, ink: .neutral) }
                if !v.note.isEmpty {
                    Text(v.note).font(MT.caption).foregroundStyle(MT.ink3).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// „Miből jött össze”: 70 points to start from, each signal's points, the score as the total — a ledger.
    private func breakdown(_ b: Brief.Regeneracio, score: Int?) -> some View {
        VStack(alignment: .leading, spacing: MT.s3) {
            MTSectionHead(title: "Miből jött össze", line: "\(b.possibleSignals) adatból \(b.usedSignals)")
            MTLedger(rows: [MTLedger.Row(label: "Alap", value: "70")] + b.contributors.map {
                MTLedger.Row(label: $0.label + ($0.detail.isEmpty ? "" : " · \($0.detail)"),
                             value: RegeneracioSumCard.pointsText($0.points),
                             ink: ($0.points ?? 0) < 0 ? .berry : (($0.points ?? 0) > 0 ? .leaf : nil))
            }, total: MTLedger.Row(label: "Regeneráció", value: score.map { "\($0)" } ?? "–"))
        }
    }

    private func trend(_ t: ScoreDetailContent.Trend) -> some View {
        VStack(alignment: .leading, spacing: MT.s3) {
            HStack(alignment: .firstTextBaseline) {
                Text(t.title).font(MT.sub).foregroundStyle(MT.ink)
                Spacer(minLength: MT.s2)
                if let s = t.status { MTChip(text: s.text, ink: .neutral, symbol: s.icon) }
            }
            MTPriceTag(value: t.value, unit: t.unit, small: true)
            MTSpark(values: t.series, ink: ink, height: 56)
        }
        .padding(MT.s5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mtMilk()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(t.accessibility)
    }
}
