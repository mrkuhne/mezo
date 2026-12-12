import SwiftUI

// B · Test — an orbit plate drawn from real values, sleep / weight / body data as three swipeable plates,
// the health watch, and the eight metrics as hairline catalogue items. Checklist: TARTALOM-LELTAR.md §Test.

struct BTestScreen: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var page: Int? = 0

    private let pageNames = ["Alvás", Fx.weightEyebrow, "Testadatok"]

    var body: some View {
        LabScroll {
            VStack(alignment: .leading, spacing: 26) {
                BHeader(title: Fx.testTitle, sub: lab.dateLine(.test)) {
                    BIconButton(kind: .calendar, label: Fx.calendarLabel, hint: Fx.calendarHint) { lab.open(.calendar(.test)) }
                }
                plate
                BWeekStrip(tab: .test) { i in
                    if i <= Fx.todayIndex {
                        if Fx.weighIns[i] { Circle().fill(pal.ink).frame(width: 5, height: 5) }
                        else { Circle().strokeBorder(pal.faint, lineWidth: 1).frame(width: 5, height: 5) }
                    }
                }
                switch lab.dataState {
                case .loading: BStatePanel(tab: .test)
                case .empty: BStatePanel(tab: .test); emptyGroups
                case .offline, .error: BStatePanel(tab: .test); content
                case .normal: content
                }
            }
            .padding(.bottom, 36)
        }
    }

    // MARK: Plate — orbits drawn from the day's own values

    private var plate: some View {
        let sleep = Double(Fx.scores[2].value) / 100, recovery = Double(Fx.scores[1].value) / 100
        let health = 9.0 / 9.0
        return BPlate(height: 230, caption: "Tábla \(Fx.dayOfYear) · \(Fx.dateShort)", trailing: "pályák: alvás · regeneráció · egészség") {
            ZStack {
                if lab.dataState == .empty || lab.dataState == .loading {
                    InkArt(name: "ink-empty", opacity: 0.8, alignment: .trailing)
                } else {
                    InkArt(name: "ink-still-rings", opacity: 0.55)
                    OrbitRings(values: [sleep, recovery, health], colors: [pal.ink, pal.recovery, pal.graphite], track: pal.ink.opacity(0.22), lineWidth: 1)
                        .frame(width: 200, height: 200)
                }
            }
        }
    }

    // MARK: Content

    @ViewBuilder private var content: some View {
        pager
        watch
        ForEach(Fx.metricGroups) { group in metricGroup(group) }
    }

    private var emptyGroups: some View {
        ForEach(Fx.metricGroups) { group in
            BSection(label: group.title) {
                Text(group.empty).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
            }
        }
    }

    // MARK: Three plates, swipeable

    private var pager: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 0) {
                    sleepPage.id(0)
                    weightPage.id(1)
                    bodyPage.id(2)
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $page)
            .scrollIndicators(.hidden)
            // The indicator: three names, the shown one underlined — also the way to jump when swiping is not an option.
            HStack(spacing: 0) {
                ForEach(0..<3, id: \.self) { i in
                    Button { withAnimation(.snappy) { page = i } } label: {
                        Text(pageNames[i]).font(.avenir(11, .demi, relativeTo: .caption2)).textCase(.uppercase).tracking(1.1)
                            .foregroundStyle((page ?? 0) == i ? pal.ink : pal.faint)
                            .overlay(alignment: .bottom) { Rectangle().fill((page ?? 0) == i ? pal.ink : .clear).frame(height: 1).offset(y: 6) }
                            .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(pageNames[i])
                    .accessibilityAddTraits((page ?? 0) == i ? .isSelected : [])
                }
            }
            .padding(.horizontal, 24)
        }
    }

    private func platePage<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 12) { content() }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background(pal.plate)
            .overlay(Rectangle().strokeBorder(pal.hair, lineWidth: 1))
            .padding(.horizontal, 24)
            .containerRelativeFrame(.horizontal)
    }

    private func eyebrow(_ text: String) -> some View {
        Text(text).font(.avenir(10.5, .demi, relativeTo: .caption2)).textCase(.uppercase).tracking(1.3).foregroundStyle(pal.ink)
    }

    private var sleepPage: some View {
        platePage {
            eyebrow(Fx.sleepEyebrow)
            Text(Fx.sleepLength).font(.avenir(50, .ultraLight, relativeTo: .largeTitle)).foregroundStyle(pal.ink).minimumScaleFactor(0.6).lineLimit(1)
            HStack(spacing: 10) {
                Text(Fx.sleepTimes).font(.avenir(15, relativeTo: .subheadline)).monospacedDigit().foregroundStyle(pal.graphite)
                Text("·").foregroundStyle(pal.faint)
                Text(Fx.sleepScore).font(.avenir(15, .demi, relativeTo: .subheadline)).foregroundStyle(pal.ink)
            }
            Text(Fx.normal).font(.avenir(14, .demi, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                .overlay(alignment: .bottom) { Rectangle().fill(pal.recovery).frame(height: 1).offset(y: 3) }
            NightBars(nights: Fx.nights, band: Fx.nightBand, color: pal.ink, quiet: pal.ink.opacity(0.28), bandColor: pal.recovery.opacity(0.16)).frame(height: 76)
            HStack(spacing: 18) {
                BLink(title: Fx.details) { lab.open(.score("alvas")) }
                BLink(title: Fx.record) { lab.open(.outside("Alvás · \(Fx.record)")) }
            }
        }
    }

    private var weightPage: some View {
        platePage {
            eyebrow(Fx.weightEyebrow)
            Text(Fx.weightGoalLine).font(.avenir(14, relativeTo: .footnote)).foregroundStyle(pal.graphite)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Fx.weightNow).font(.avenir(50, .ultraLight, relativeTo: .largeTitle)).foregroundStyle(pal.ink)
                Text(Fx.weightUnit).font(.avenir(16, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
            }
            .accessibilityElement(children: .combine)
            Sparkline(values: Fx.weightTrend, color: pal.ink, lineWidth: 1, scatter: true).frame(height: 46)
            VStack(alignment: .leading, spacing: 3) {
                Text(Fx.weightPace).font(.avenir(14, .demi, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                Text("\(Fx.weightToday) · \(Fx.weightDelta)").font(.avenir(14, relativeTo: .footnote)).foregroundStyle(pal.graphite)
                Text(Fx.weightLeft).font(.avenir(14, relativeTo: .footnote)).foregroundStyle(pal.graphite)
            }
            HStack(spacing: 14) {
                LabQuietButton(title: Fx.weigh) { lab.open(.outside(Fx.weigh)) }
                BLink(title: Fx.details) { lab.open(.outside(Fx.weightEyebrow)) }
            }
        }
    }

    private var bodyPage: some View {
        platePage {
            eyebrow(Fx.bodyEyebrow)
            Text(Fx.baseLabel).font(.avenir(14, relativeTo: .footnote)).foregroundStyle(pal.graphite)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Fx.baseValue).font(.avenir(50, .ultraLight, relativeTo: .largeTitle)).foregroundStyle(pal.ink)
                Text("kcal").font(.avenir(16, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
            }
            .accessibilityElement(children: .combine)
            Text(Fx.baseLine).font(.serif(16, relativeTo: .body)).foregroundStyle(pal.ink)
            Sparkline(values: Fx.baseHistory, color: pal.ink, lineWidth: 1, scatter: true).frame(height: 46)
            Text(Fx.baseFoot).font(.avenir(14, relativeTo: .footnote)).foregroundStyle(pal.graphite)
            LabQuietButton(title: Fx.open) { lab.open(.outside(Fx.bodyEyebrow)) }
        }
    }

    // MARK: Health watch

    private var watch: some View {
        BSection(label: Fx.watchEyebrow, stacked: true) {
            Text(Fx.watchHeadline).font(.serif(24, relativeTo: .title2)).foregroundStyle(pal.ink)
            Text(Fx.watchSentence).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(Fx.healthCount).font(.avenir(44, .ultraLight, relativeTo: .largeTitle)).foregroundStyle(pal.ink)
                Text(Fx.healthWord).font(.avenir(15, .demi, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                    .overlay(alignment: .bottom) { Rectangle().fill(pal.recovery).frame(height: 1).offset(y: 3) }
            }
            .accessibilityElement(children: .combine)
            StepDots(total: 9, done: 9, color: pal.recovery, track: pal.hair, size: 6, spacing: 6)
        }
    }

    // MARK: Metrics

    private func metricGroup(_ group: Fx.MetricGroup) -> some View {
        BSection(label: group.title, stacked: true) {
            ForEach(Array(group.metrics.enumerated()), id: \.element.id) { i, metric in
                if i > 0 { Rectangle().fill(pal.hair).frame(height: 1) }
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(metric.title).font(.avenir(15.5, .demi, relativeTo: .callout)).foregroundStyle(pal.ink)
                        Spacer(minLength: 6)
                        Text(metric.span).font(.avenir(12, relativeTo: .caption)).foregroundStyle(pal.graphite)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(metric.value).font(.avenir(40, .ultraLight, relativeTo: .largeTitle)).foregroundStyle(pal.ink).lineLimit(1).minimumScaleFactor(0.6)
                        Text(metric.unit).font(.avenir(13, relativeTo: .footnote)).foregroundStyle(pal.graphite)
                    }
                    Text(metric.status).font(.avenir(13, .demi, relativeTo: .footnote)).foregroundStyle(pal.ink)
                        .overlay(alignment: .bottom) { Rectangle().fill(metric.status == Fx.normal ? pal.hair : pal.recovery).frame(height: 1).offset(y: 3) }
                    Sparkline(values: metric.series, band: metric.band, color: pal.ink, bandColor: pal.ink.opacity(0.08), lineWidth: 1,
                              scatter: metric.series.count <= 12).frame(height: 46)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(metric.title), \(metric.span), \(metric.value) \(metric.unit), \(metric.status)")
            }
        }
    }
}
