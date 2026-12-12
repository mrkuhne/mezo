import SwiftUI

// D · Test — the home ground of the concept: "Az emberi rendszer", a tall organic figure with the measured values on
// leader lines; then sleep, weight and body data as plates, and the metric groups as a small grid of figures,
// each over the usual band.

struct DTestScreen: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LabScroll {
            VStack(alignment: .leading, spacing: 26) {
                DHeader(title: Fx.testTitle, sub: lab.dateLine(.test)) {
                    DIconButton(kind: .calendar, label: Fx.calendarLabel, hint: Fx.calendarHint) { lab.open(.calendar(.test)) }
                }
                DWeekStrip(tab: .test, spoken: { i in
                    "\(LabState.dayNames[i]) \(Fx.weekNumbers[i]), \(Fx.weighIns[i] ? "volt mérés" : "nem volt mérés")"
                }) { i in
                    Group {
                        if Fx.weighIns[i] { RoundedRectangle(cornerRadius: 1.5).fill(pal.recovery).frame(width: 7, height: 7).rotationEffect(.degrees(45)) }
                        else { RoundedRectangle(cornerRadius: 1.5).strokeBorder(pal.faint, lineWidth: 1).frame(width: 7, height: 7).rotationEffect(.degrees(45)) }
                    }
                }
                switch lab.dataState {
                case .loading, .empty:
                    DStatePanel(tab: .test)
                case .offline, .error:
                    DNotice(tab: .test)
                    content
                case .normal:
                    content
                }
            }
            .padding(.bottom, 36)
        }
    }

    @ViewBuilder private var content: some View {
        humanSystem
        sleepScene
        weightScene
        bodyScene
        groups
    }

    // MARK: The human system

    private struct Pin { let id: String; let side: DCallout.Side; let y: CGFloat; let ax: CGFloat; let ay: CGFloat }
    private let pins: [Pin] = [
        Pin(id: "spo2", side: .left, y: 0.1, ax: 0.5, ay: 0.14),
        Pin(id: "resp", side: .left, y: 0.3, ax: 0.47, ay: 0.27),
        Pin(id: "rhr", side: .left, y: 0.5, ax: 0.48, ay: 0.36),
        Pin(id: "fat", side: .left, y: 0.72, ax: 0.5, ay: 0.55),
        Pin(id: "temp", side: .right, y: 0.1, ax: 0.57, ay: 0.12),
        Pin(id: "hrv", side: .right, y: 0.3, ax: 0.53, ay: 0.3),
        Pin(id: "lean", side: .right, y: 0.5, ax: 0.6, ay: 0.42),
        Pin(id: "vo2", side: .right, y: 0.72, ax: 0.54, ay: 0.74),
    ]

    private var humanSystem: some View {
        let all = Dictionary(uniqueKeysWithValues: Fx.metricGroups.flatMap(\.metrics).map { ($0.id, $0) })
        let empty = lab.dataState == .empty || lab.dataState == .loading
        let callouts: [DCallout] = pins.compactMap { pin in
            guard let m = all[pin.id] else { return nil }
            let color = m.status == Fx.better ? pal.recovery : pal.graphite
            return DCallout(id: m.id, side: pin.side, y: pin.y, anchor: DCallout.unit(pin.ax, pin.ay), label: m.title,
                            value: m.value, unit: m.unit, sub: m.status, color: color,
                            spoken: "\(m.title) \(m.value) \(m.unit), \(m.status), \(m.span)")
        }
        return VStack(alignment: .leading, spacing: 14) {
            DSection(index: "01", title: Fx.watchEyebrow, trailing: "\(Fx.healthCount) \(Fx.healthWord)") {
                VStack(alignment: .leading, spacing: 10) {
                    Text(Fx.watchHeadline).font(.avenir(22, .medium, relativeTo: .title2)).foregroundStyle(pal.ink)
                    Text(Fx.watchSentence).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(pal.graphite)
                }
            }
            figureBlock(callouts: callouts, empty: empty)
        }
    }

    private func figureBlock(callouts: [DCallout], empty: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            DMap(height: 520, callouts: empty ? [] : callouts) { size in
                ZStack {
                    InkArt(name: "ink-bioform", fill: false, opacity: empty ? 0.25 : 0.9)
                        .frame(width: size.width * 0.5, height: size.height - 20)
                        .position(x: size.width / 2, y: size.height / 2)
                }
            }
            DCaption(number: 1, text: "Az emberi rendszer", trailing: "\(Fx.healthCount) \(Fx.healthWord)")
        }
    }

    // MARK: Sleep

    private var sleepScene: some View {
        DSection(index: "02", title: Fx.sleepEyebrow) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(Fx.sleepLength).font(.avenir(40, .ultraLight, relativeTo: .largeTitle)).foregroundStyle(pal.ink)
                    Text(Fx.sleepScore).font(.avenir(15, .demi, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                }
                HStack(spacing: 10) {
                    Text(Fx.sleepTimes).font(.mono(13)).foregroundStyle(pal.graphite)
                    Text(Fx.normal).dMono(10).foregroundStyle(pal.recovery)
                }
                SleepStrata(stages: Fx.sleepStages, color: pal.ink, corner: 3).frame(height: 20)
                HStack(spacing: 0) {
                    ForEach(Array(Fx.sleepStages.enumerated()), id: \.offset) { _, s in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(s.name).dMono(9.5).foregroundStyle(pal.graphite).lineLimit(1).minimumScaleFactor(0.7)
                            Text("\(s.minutes) p").font(.avenir(13, .medium, relativeTo: .footnote)).foregroundStyle(pal.ink)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .accessibilityElement(children: .combine)
                NightBars(nights: Fx.nights, band: Fx.nightBand, color: pal.ink, quiet: pal.ink.opacity(0.28), bandColor: pal.recoveryTint, corner: 3)
                    .frame(height: 60)
                HStack(spacing: 12) {
                    LabQuietButton(title: Fx.details) { lab.open(.score("alvas")) }
                    LabQuietButton(title: Fx.record) { lab.open(.outside(Fx.record)) }
                }
            }
            .dPlate()
        }
    }

    // MARK: Weight

    private var weightScene: some View {
        DSection(index: "03", title: Fx.weightEyebrow, trailing: Fx.weightGoalLine) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(Fx.weightNow).font(.avenir(44, .ultraLight, relativeTo: .largeTitle)).foregroundStyle(pal.ink)
                    Text(Fx.weightUnit).font(.mono(13)).foregroundStyle(pal.graphite)
                }
                Sparkline(values: Fx.weightTrend, band: Fx.weightTarget...(Fx.weightTarget + 0.4), color: pal.recovery, bandColor: pal.recoveryTint, lineWidth: 1.5)
                    .frame(height: 64)
                VStack(alignment: .leading, spacing: 4) {
                    readingLine(Fx.weightPace)
                    readingLine(Fx.weightToday)
                    readingLine(Fx.weightDelta)
                    readingLine(Fx.weightLeft)
                }
                HStack(spacing: 12) {
                    LabQuietButton(title: Fx.details) { lab.open(.outside("\(Fx.weightEyebrow) · \(Fx.details)")) }
                    LabPrimaryButton(title: Fx.weigh) { lab.open(.outside(Fx.weigh)) }.frame(maxWidth: 160)
                }
            }
            .dPlate()
        }
    }

    private func readingLine(_ text: String) -> some View {
        HStack(spacing: 8) {
            Rectangle().fill(pal.ink.opacity(0.4)).frame(width: 10, height: 1)
            Text(text).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(pal.ink)
        }
    }

    // MARK: Body data

    private var bodyScene: some View {
        DSection(index: "04", title: Fx.bodyEyebrow) {
            VStack(alignment: .leading, spacing: 10) {
                Text(Fx.baseLabel).dMono(10.5, .semibold).foregroundStyle(pal.ink)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(Fx.baseValue).font(.avenir(40, .ultraLight, relativeTo: .largeTitle)).foregroundStyle(pal.ink)
                    Text("kcal").font(.mono(13)).foregroundStyle(pal.graphite)
                }
                Text(Fx.baseLine).font(.avenir(15, relativeTo: .subheadline)).foregroundStyle(pal.ink)
                Sparkline(values: Fx.baseHistory, color: pal.ink, lineWidth: 1.4).frame(height: 56)
                Text(Fx.baseFoot).dMono(10.5).foregroundStyle(pal.graphite)
                LabQuietButton(title: Fx.open) { lab.open(.outside(Fx.bodyEyebrow)) }
            }
            .dPlate()
        }
    }

    // MARK: Metric groups

    private var groups: some View {
        VStack(alignment: .leading, spacing: 26) {
            ForEach(Array(Fx.metricGroups.enumerated()), id: \.element.id) { gi, group in
                DSection(index: String(format: "%02d", 5 + gi), title: group.title) {
                    let rows = stride(from: 0, to: group.metrics.count, by: 2).map { Array(group.metrics[$0..<min($0 + 2, group.metrics.count)]) }
                    VStack(spacing: 10) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                            DGrid(spacing: 10) {
                                ForEach(row) { m in metricPlate(m) }
                                if row.count == 1 && typeSize < .xxLarge { Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
                            }
                        }
                    }
                }
            }
        }
    }

    private func metricPlate(_ m: Fx.Metric) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(m.title).dMono(10, .semibold, tracking: 0.3).foregroundStyle(pal.ink).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            Text(m.span).font(.mono(10)).foregroundStyle(pal.graphite)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(m.value).font(.avenir(26, .regular, relativeTo: .title2)).foregroundStyle(pal.ink)
                Text(m.unit).font(.mono(10.5)).foregroundStyle(pal.graphite).lineLimit(1).minimumScaleFactor(0.6)
            }
            Sparkline(values: m.series, band: m.band, color: m.status == Fx.better ? pal.recovery : pal.ink, bandColor: pal.recoveryTint, lineWidth: 1.3)
                .frame(height: 44)
            Text(m.status).font(.avenir(12.5, .medium, relativeTo: .caption)).foregroundStyle(m.status == Fx.better ? pal.recovery : pal.graphite)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .dPlate(padding: 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(m.title), \(m.span), \(m.value) \(m.unit), \(m.status)")
    }
}
