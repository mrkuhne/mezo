import SwiftUI

// A · Test — sleep, weight and body data as three rows with a trend each, then the eight metrics in a two-column grid.

struct ATestScreen: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LabScroll {
            VStack(alignment: .leading, spacing: 0) {
                AHeader(title: Fx.testTitle, sub: lab.dateLine(.test)) {
                    AIconButton(kind: .calendar, label: Fx.calendarLabel, hint: Fx.calendarHint) { lab.open(.calendar(.test)) }
                }
                AWeekStrip(tab: .test) { i in
                    AMarkView(mark: Fx.weighIns[i] ? .filled : (i > Fx.todayIndex ? .none : .hollow), color: pal.ink, size: 8)
                }
                switch lab.dataState {
                case .loading, .empty:
                    AStatePanel(tab: .test)
                case .offline, .error:
                    AStatePanel(tab: .test)
                    content
                case .normal:
                    content
                }
            }
            .padding(.bottom, 36)
        }
    }

    @ViewBuilder private var content: some View {
        sleep
        weight
        body_
        watch
        ForEach(Fx.metricGroups) { group in metricGroup(group) }
    }

    // MARK: Alvás

    private var sleep: some View {
        ASection(label: Fx.sleepEyebrow, summary: Fx.sleepScore, top: 22) {
            VStack(alignment: .leading, spacing: 10) {
                ASplit(alignment: .firstTextBaseline) {
                    Text(Fx.sleepLength).font(.aFig(32)).foregroundStyle(pal.ink)
                } trail: {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(Fx.sleepTimes).font(.aFig(14)).foregroundStyle(pal.ink)
                        Text(Fx.normal).font(.aSmall()).foregroundStyle(pal.graphite)
                    }
                }
                NightBars(nights: Fx.nights, band: Fx.nightBand, color: pal.ink, quiet: pal.faint, bandColor: pal.ink.opacity(0.12), corner: 1)
                    .frame(height: 58)
            }
            .padding(.vertical, 12).overlay(alignment: .bottom) { ARule() }
            HStack(spacing: 24) {
                ALink(title: Fx.details) { lab.open(.score("alvas")) }
                ALink(title: Fx.record) { lab.open(.outside("\(Fx.sleepEyebrow) · \(Fx.record)")) }
            }
        }
    }

    // MARK: Súly

    private var weight: some View {
        ASection(label: Fx.weightEyebrow, summary: Fx.weightGoalLine) {
            VStack(alignment: .leading, spacing: 10) {
                ASplit(alignment: .lastTextBaseline, trailWidth: 140) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(Fx.weightNow).font(.aFig(32)).foregroundStyle(pal.ink)
                            Text(Fx.weightUnit).font(.aText(14)).foregroundStyle(pal.graphite)
                        }
                        Text(Fx.weightPace).font(.aSmall()).foregroundStyle(pal.graphite)
                    }
                } trail: {
                    Sparkline(values: Fx.weightTrend, color: pal.ink, lineWidth: 1.25).frame(height: 42)
                }
            }
            .padding(.vertical, 12).overlay(alignment: .bottom) { ARule() }
            figure(Fx.weightToday)
            figure(Fx.weightDelta)
            figure(Fx.weightLeft)
            HStack(spacing: 18) {
                ALink(title: Fx.details) { lab.open(.outside("\(Fx.weightEyebrow) · \(Fx.details)")) }
                LabQuietButton(title: Fx.weigh) { lab.open(.outside(Fx.weigh)) }
            }
            .padding(.top, 4)
        }
    }

    private func figure(_ text: String) -> some View {
        Text(text).font(.aText(14.5)).foregroundStyle(pal.ink).aRow(minHeight: 38)
    }

    // MARK: Testadatok

    private var body_: some View {
        ASection(label: Fx.bodyEyebrow) {
            VStack(alignment: .leading, spacing: 10) {
                ASplit(alignment: .lastTextBaseline, trailWidth: 140) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Fx.baseLabel).font(.aSmall()).foregroundStyle(pal.graphite)
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(Fx.baseValue).font(.aFig(32)).foregroundStyle(pal.ink)
                            Text("kcal").font(.aText(14)).foregroundStyle(pal.graphite)
                        }
                        Text(Fx.baseLine).font(.aSmall()).foregroundStyle(pal.graphite)
                    }
                } trail: {
                    Sparkline(values: Fx.baseHistory, color: pal.ink, lineWidth: 1.25).frame(height: 42)
                }
                Text(Fx.baseFoot).font(.aSmall()).foregroundStyle(pal.graphite)
            }
            .padding(.vertical, 12).overlay(alignment: .bottom) { ARule() }
            ALink(title: Fx.open) { lab.open(.outside(Fx.bodyEyebrow)) }
        }
    }

    // MARK: Egészségfigyelő

    private var watch: some View {
        ASection(label: Fx.watchEyebrow, summary: "\(Fx.healthCount) \(Fx.healthWord)", sense: .recovery) {
            VStack(alignment: .leading, spacing: 6) {
                Text(Fx.watchHeadline).font(.sf(18, .semibold, relativeTo: .headline)).foregroundStyle(pal.ink)
                Text(Fx.watchSentence).font(.aText(14.5)).foregroundStyle(pal.graphite)
                StepDots(total: 9, done: 9, color: pal.recovery, track: pal.hair, size: 8, spacing: 4, square: true).padding(.top, 2)
            }
            .padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: Metric groups — two columns, a trend over the usual band in each cell

    private func metricGroup(_ group: Fx.MetricGroup) -> some View {
        let pairs = stride(from: 0, to: group.metrics.count, by: 2).map { Array(group.metrics[$0..<min($0 + 2, group.metrics.count)]) }
        return ASection(label: group.title) {
            if typeSize.isAccessibilitySize {
                ForEach(group.metrics) { m in cell(m).aRow() }
            } else {
                ForEach(Array(pairs.enumerated()), id: \.offset) { _, pair in
                    HStack(alignment: .top, spacing: 0) {
                        ForEach(Array(pair.enumerated()), id: \.offset) { i, m in
                            cell(m)
                                .padding(.leading, i == 0 ? 0 : 12).padding(.trailing, i == 0 && pair.count > 1 ? 12 : 0)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .overlay(alignment: .leading) { if i == 1 { Rectangle().fill(pal.hair).frame(width: 1) } }
                        }
                        if pair.count == 1 { Spacer().frame(maxWidth: .infinity) }
                    }
                    .padding(.vertical, 10)
                    .overlay(alignment: .bottom) { ARule() }
                }
            }
        }
    }

    private func cell(_ m: Fx.Metric) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(m.title).font(.aHead(12.5)).foregroundStyle(pal.ink).lineLimit(2).minimumScaleFactor(0.8)
            }
            Text(m.span).font(.aSmall(11)).foregroundStyle(pal.graphite)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(m.value).font(.aFig(24)).foregroundStyle(pal.ink).lineLimit(1).minimumScaleFactor(0.7)
                Text(m.unit).font(.aSmall(11)).foregroundStyle(pal.graphite).lineLimit(1).minimumScaleFactor(0.6)
            }
            Sparkline(values: m.series, band: m.band, color: pal.recovery, bandColor: pal.recovery.opacity(0.18), lineWidth: 1.25)
                .frame(height: 34)
            Text(m.status).font(.aSmall(11.5)).foregroundStyle(pal.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(m.title), \(m.span), \(m.value) \(m.unit), \(m.status)")
    }
}
