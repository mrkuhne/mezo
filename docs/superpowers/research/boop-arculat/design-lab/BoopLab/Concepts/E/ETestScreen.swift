import SwiftUI

// E · Test — the science page: figures with captions, the three scenes, the health watch and the metric tables.

struct ETestScreen: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LabScroll {
            VStack(alignment: .leading, spacing: 28) {
                EMasthead(title: Fx.testTitle, dateline: [lab.dateLine(.test), "\(Fx.healthCount) \(Fx.healthWord)"]) {
                    EIconButton(symbol: "calendar", label: Fx.calendarLabel, hint: Fx.calendarHint) { lab.open(.calendar(.test)) }
                }
                switch lab.dataState {
                case .loading, .empty: EStatePanel(tab: .test)
                case .offline, .error: EStatePanel(tab: .test); content
                case .normal: content
                }
            }
            .padding(.bottom, 30)
        }
    }

    @ViewBuilder private var content: some View {
        EWeekStrip(tab: .test, interactive: false, minHeight: 72) { i, selected in
            let c = selected ? pal.onInverse : pal.ink
            if i > Fx.todayIndex { Color.clear.frame(width: 12, height: 12) }
            else if Fx.weighIns[i] { Rectangle().fill(c).frame(width: 12, height: 12) }
            else { Rectangle().fill(c.opacity(0.5)).frame(width: 10, height: 1.5).frame(height: 12) }
        }
        sleep
        weight
        body_
        watch
        ForEach(Fx.metricGroups) { group in metricGroup(group) }
    }

    private var twoCol: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(alignment: .top, spacing: 16))
    }

    // MARK: Alvás

    private var sleep: some View {
        ESection(title: Fx.sleepEyebrow) {
            twoCol {
                VStack(alignment: .leading, spacing: 4) {
                    Text(Fx.sleepLength).font(.serif(52, .bold, relativeTo: .largeTitle)).monospacedDigit().foregroundStyle(pal.ink)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text(Fx.sleepTimes).font(.sf(16, .regular, relativeTo: .body)).foregroundStyle(pal.graphite)
                }
                Spacer(minLength: 0)
                VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 4) {
                    ECaps(Fx.normal, size: 11, color: pal.recovery)
                    Text(Fx.sleepScore).font(.serif(24, .bold, relativeTo: .title2)).foregroundStyle(pal.ink)
                }
            }
            NightBars(nights: Fx.nights, band: Fx.nightBand, color: pal.ink, quiet: pal.faint, bandColor: pal.ink.opacity(0.10), corner: 0)
                .frame(height: 96)
                .accessibilityLabel("\(Fx.sleepEyebrow), \(Fx.sleepLength), \(Fx.normal)")
            HStack(spacing: 20) {
                ELink(title: Fx.details) { lab.open(.score("alvas")) }
                LabQuietButton(title: Fx.record) { lab.open(.outside(Fx.record)) }
            }
        }
    }

    // MARK: Súly

    private var weight: some View {
        ESection(title: Fx.weightEyebrow, note: Fx.weightGoalLine) {
            twoCol {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(Fx.weightNow).font(.serif(52, .bold, relativeTo: .largeTitle)).monospacedDigit().foregroundStyle(pal.ink)
                    Text(Fx.weightUnit).font(.serif(20, .regular, relativeTo: .title3)).foregroundStyle(pal.graphite)
                }
                Sparkline(values: Fx.weightTrend, band: nil, color: pal.ink, lineWidth: 1.4).frame(height: 54).accessibilityHidden(true)
            }
            EFactRow(items: [(value: Fx.weightToday.replacingOccurrences(of: "Ma mérve: ", with: ""), label: "Ma mérve"),
                             (value: Fx.weightDelta.replacingOccurrences(of: " a trendhez", with: ""), label: "a trendhez"),
                             (value: Fx.weightLeft.replacingOccurrences(of: "Még ", with: "").replacingOccurrences(of: " a célig", with: ""), label: "még a célig")],
                     size: 21)
            Text(Fx.weightPace).font(.serif(17, .regular, relativeTo: .body)).italic().foregroundStyle(pal.graphite)
            HStack(spacing: 20) {
                LabPrimaryButton(title: Fx.weigh, sense: .load) { lab.open(.outside(Fx.weigh)) }.frame(maxWidth: 200)
                ELink(title: Fx.details) { lab.open(.outside(Fx.weightEyebrow)) }
            }
        }
    }

    // MARK: Testadatok

    private var body_: some View {
        ESection(title: Fx.bodyEyebrow) {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    ECaps(Fx.baseLabel, color: pal.graphite)
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(Fx.baseValue).font(.serif(46, .bold, relativeTo: .largeTitle)).monospacedDigit().foregroundStyle(pal.ink)
                        Text("kcal").font(.serif(18, .regular, relativeTo: .body)).foregroundStyle(pal.graphite)
                    }
                    Text(Fx.baseLine).font(.sf(14, .regular, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
                }
                Sparkline(values: Fx.baseHistory, color: pal.ink, lineWidth: 1.4).frame(height: 60).accessibilityHidden(true)
            }
            Text(Fx.baseFoot).font(.serif(17, .regular, relativeTo: .body)).italic().foregroundStyle(pal.graphite)
            LabQuietButton(title: Fx.open) { lab.open(.outside(Fx.bodyEyebrow)) }
        }
    }

    // MARK: Egészségfigyelő

    private var watch: some View {
        ESection(title: Fx.watchEyebrow) {
            twoCol {
                VStack(alignment: .leading, spacing: 8) {
                    Text(Fx.watchHeadline).font(.serif(30, .bold, relativeTo: .title)).foregroundStyle(pal.ink).fixedSize(horizontal: false, vertical: true)
                    Text(Fx.watchSentence).font(.serif(18, .regular, relativeTo: .body)).lineSpacing(3).foregroundStyle(pal.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(Fx.healthCount).font(.serif(44, .bold, relativeTo: .largeTitle)).monospacedDigit().foregroundStyle(pal.recovery)
                    ECaps(Fx.healthWord, color: pal.recovery)
                }
                .padding(.leading, typeSize.isAccessibilitySize ? 0 : 4)
            }
            StepDots(total: 9, done: 9, color: pal.recovery, track: pal.hair, size: 10, spacing: 6, square: true).accessibilityHidden(true)
        }
    }

    // MARK: Metric tables

    private func metricGroup(_ group: Fx.MetricGroup) -> some View {
        ESection(title: group.title) {
            EGrid(items: group.metrics.map { m in
                AnyView(VStack(alignment: .leading, spacing: 4) {
                    Text(m.title).font(.serif(18, .bold, relativeTo: .headline)).foregroundStyle(pal.ink)
                    ECaps(m.span, size: 10, color: pal.graphite)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(m.value).font(.serif(34, .bold, relativeTo: .title)).monospacedDigit().foregroundStyle(pal.ink)
                            .lineLimit(1).minimumScaleFactor(0.6)
                        Text(m.unit).font(.sf(12, .regular, relativeTo: .caption)).foregroundStyle(pal.graphite).lineLimit(1).minimumScaleFactor(0.6)
                    }
                    Text(m.status).font(.sf(13, .bold, relativeTo: .footnote)).foregroundStyle(m.status == Fx.better ? pal.recovery : pal.ink)
                    Sparkline(values: m.series, band: m.band, color: pal.ink, bandColor: pal.ink.opacity(0.12), lineWidth: 1.3).frame(height: 38)
                        .accessibilityHidden(true)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(m.title), \(m.span), \(m.value) \(m.unit), \(m.status)"))
            })
        }
    }
}
