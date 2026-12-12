import SwiftUI

// C · Test — the weakest ground of this direction, so the loudness is kept down: one big weight figure with an arrow,
// the health metrics as a scoreboard grid. Same order as the shipped tab (TARTALOM-LELTAR.md §Test).

struct CTestScreen: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LabScroll {
            VStack(spacing: 0) {
                CHeader(title: Fx.testTitle, sub: lab.dateLine(.test)) {
                    CIconButton(.calendar, label: Fx.calendarLabel, hint: Fx.calendarHint) { lab.open(.calendar(.test)) }
                }
                CBand(.paper, top: 0, bottom: 0, hPad: 0) { p in
                    CWeekStrip(tab: .test, pickable: false, markHeight: 14, markLabel: { Fx.weighIns[$0] ? "mérés volt" : "nincs mérés" }) { i, fg in
                        Rectangle().fill(Fx.weighIns[i] ? fg : Color.clear)
                            .overlay(Rectangle().strokeBorder(fg.opacity(Fx.weighIns[i] ? 0 : 0.4), lineWidth: 2))
                            .frame(width: 12, height: 12)
                    }
                    CRule()
                }
                switch lab.dataState {
                case .loading, .empty: CStatePanel(tab: .test)
                case .offline, .error: CStatePanel(tab: .test); content
                case .normal: content
                }
            }
            .padding(.bottom, 8)
        }
    }

    @ViewBuilder private var content: some View {
        sleepBand
        weightBand
        bodyBand
        watchBand
        ForEach(Array(Fx.metricGroups.enumerated()), id: \.offset) { index, group in
            groupBand(group, kind: index % 2 == 0 ? .inverse : .paper, tone: index == 0 ? 0 : 1)
        }
    }

    // MARK: Sleep

    private var sleepBand: some View {
        CBand(.inverse, top: 28, bottom: 30, art: { _ in InkArt(name: "ink-sleep-strata", opacity: 0.3, alignment: .topTrailing) }) { p in
            CLabel(text: Fx.sleepEyebrow, color: p.ink)
            CHero(text: Fx.sleepLength, size: 96, caps: false)
            HStack(spacing: 10) {
                Text(Fx.sleepTimes).font(.avenir(18, .medium, relativeTo: .body)).foregroundStyle(p.ink)
                Spacer(minLength: 6)
                Text(Fx.sleepScore).font(.avenir(18, .demi, relativeTo: .body)).foregroundStyle(p.ink)
            }
            HStack(spacing: 8) {
                Rectangle().strokeBorder(p.ink, lineWidth: 2).frame(width: 12, height: 12)
                Text(Fx.normal).font(.avenir(16, .demi, relativeTo: .callout)).foregroundStyle(p.ink)
            }
            NightBars(nights: Fx.nights, band: Fx.nightBand, color: p.ink, quiet: p.faint, bandColor: p.ink.opacity(0.2), corner: 0)
                .frame(height: 130).padding(.top, 6)
            HStack(spacing: 14) {
                CButton(Fx.details, style: .quiet) { lab.open(.score("alvas")) }
                CButton(Fx.record, style: .blue) { lab.open(.outside("\(Fx.sleepEyebrow) · \(Fx.record)")) }
            }
        }
    }

    // MARK: Weight

    private var weightBand: some View {
        CBand(.paper, top: 30, bottom: 32) { p in
            CLabel(text: Fx.weightEyebrow, color: p.ink)
            Text(Fx.weightGoalLine).font(.avenir(16, .medium, relativeTo: .callout)).foregroundStyle(p.graphite)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                CHero(text: Fx.weightNow, size: 120)
                Text(Fx.weightUnit).font(.avenir(24, .medium, relativeTo: .title2)).foregroundStyle(p.ink)
                CTriangle(down: true).fill(p.ink).frame(width: 30, height: 24).accessibilityHidden(true)
            }
            .accessibilityElement(children: .ignore).accessibilityLabel("\(Fx.weightNow) \(Fx.weightUnit), \(Fx.weightPace)")
            Text(Fx.weightPace).font(.avenir(17, .demi, relativeTo: .body)).foregroundStyle(p.ink)
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
            layout {
                scoreCell(Fx.weightToday, p)
                scoreCell(Fx.weightDelta, p)
                scoreCell(Fx.weightLeft, p)
            }
            .overlay(Rectangle().strokeBorder(p.ink, lineWidth: 2))
            HStack(spacing: 14) {
                CButton(Fx.details, style: .quiet) { lab.open(.outside("\(Fx.weightEyebrow) · \(Fx.details)")) }
                CButton(Fx.weigh, style: .blue) { lab.open(.outside(Fx.weigh)) }
            }
        }
    }

    private func scoreCell(_ text: String, _ p: Palette) -> some View {
        Text(text).font(.avenir(15, .demi, relativeTo: .subheadline)).foregroundStyle(p.ink)
            .multilineTextAlignment(.leading)
            .padding(12).frame(maxWidth: .infinity, minHeight: 64, alignment: .topLeading)
            .overlay(Rectangle().strokeBorder(p.hair, lineWidth: 1))
    }

    // MARK: Body data

    private var bodyBand: some View {
        CBand(.inverse, top: 30, bottom: 32) { p in
            CLabel(text: Fx.bodyEyebrow, color: p.ink)
            Text(Fx.baseLabel).font(.avenir(17, .demi, relativeTo: .headline)).foregroundStyle(p.ink)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                CHero(text: Fx.baseValue, size: 96)
                Text("kcal").font(.avenir(22, .medium, relativeTo: .title3)).foregroundStyle(p.ink)
            }
            Text(Fx.baseLine).font(.avenir(16, relativeTo: .callout)).foregroundStyle(p.graphite)
            Sparkline(values: Fx.baseHistory, color: p.load, lineWidth: 2).frame(height: 72)
            Text(Fx.baseFoot).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(p.graphite)
            CButton(Fx.open, style: .quiet) { lab.open(.outside(Fx.bodyEyebrow)) }
        }
    }

    // MARK: Health monitor

    private var watchBand: some View {
        CBand(.paper, top: 30, bottom: 32, art: { _ in InkArt(name: "ink-still-horizon", opacity: 0.4, alignment: .bottom).offset(y: 90) }) { p in
            CLabel(text: Fx.watchEyebrow, color: p.ink)
            CTitle(text: Fx.watchHeadline, size: 40)
            Text(Fx.watchSentence).font(.avenir(17, relativeTo: .body)).foregroundStyle(p.graphite)
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                CHero(text: Fx.healthCount, size: 88, color: p.recovery)
                Text(Fx.healthWord).font(.avenir(22, .medium, relativeTo: .title3)).foregroundStyle(p.ink)
            }
            .padding(.bottom, 30)
        }
    }

    // MARK: Metric groups — a scoreboard grid

    private func groupBand(_ group: Fx.MetricGroup, kind: CBandKind, tone: Int) -> some View {
        CBand(kind, top: 30, bottom: 34) { p in
            CTitle(text: group.title, size: 36)
            let cols = typeSize.isAccessibilitySize ? 1 : 2
            let rows = stride(from: 0, to: group.metrics.count, by: cols).map { Array(group.metrics[$0..<min($0 + cols, group.metrics.count)]) }
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 0) {
                        ForEach(row) { tile($0, p, tone) }
                        if row.count < cols { Color.clear.frame(maxWidth: .infinity) }
                    }
                }
            }
            .overlay(Rectangle().strokeBorder(p.ink, lineWidth: 2))
        }
    }

    private func tile(_ m: Fx.Metric, _ p: Palette, _ tone: Int) -> some View {
        let better = m.status == Fx.better
        let color = tone == 0 ? p.ink : p.recovery
        return VStack(alignment: .leading, spacing: 4) {
            Text("\(m.title) · \(m.span)").font(.avenir(12.5, .demi, relativeTo: .caption)).foregroundStyle(p.graphite)
                .lineLimit(2).frame(minHeight: 32, alignment: .topLeading)
            Text(m.value).font(.condensed(46, .heavy, relativeTo: .title)).foregroundStyle(p.ink).lineLimit(1).minimumScaleFactor(0.5)
            Text(m.unit).font(.avenir(13, relativeTo: .footnote)).foregroundStyle(p.graphite).lineLimit(1).minimumScaleFactor(0.7)
            HStack(spacing: 6) {
                if better { CTriangle(down: false).fill(color).frame(width: 11, height: 9) } else { Rectangle().strokeBorder(color, lineWidth: 2).frame(width: 10, height: 10) }
                Text(m.status).font(.avenir(13, .demi, relativeTo: .footnote)).foregroundStyle(p.ink).lineLimit(2)
            }
            Sparkline(values: m.series, band: m.band, color: color, bandColor: color.opacity(0.2), lineWidth: 2).frame(height: 44)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .overlay(Rectangle().strokeBorder(p.hair, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(m.title), \(m.span): \(m.value) \(m.unit), \(m.status)")
    }
}
