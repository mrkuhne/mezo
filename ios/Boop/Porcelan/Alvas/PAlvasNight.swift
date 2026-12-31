import SwiftUI
import BoopCore
import BoopDesign

/// How long he slept, the numbers large and their units small: „6 óra 11 perc", and under it the time in bed.
struct PAlvasLength: View {
    let night: Night
    /// The hours over the minutes: beside a figure.
    var stacked = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let h = night.totalMin / 60, m = night.totalMin % 60
        let parts = (h > 0 ? [("\(h)", "óra")] : []) + (m > 0 || h == 0 ? [("\(m)", "perc")] : [])
        let line = stacked || typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: stacked ? -6 : 0))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
        VStack(alignment: .leading, spacing: stacked ? 8 : 4) {
            line {
                ForEach(parts, id: \.1) { n, unit in
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(n).font(PCFont.number(stacked ? 54 : 48, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                        Text(unit).font(PCFont.display(22, .medium, relativeTo: .title2)).foregroundStyle(PC.ink)
                    }
                    .fixedSize()
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
            if let bed = PAlvasText.inBed(night) {
                Text(bed).font(PCCalm.says).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([PAlvasText.spoken(night), PAlvasText.inBed(night)].compactMap { $0 }.joined(separator: " "))
    }
}

/// One night as the lead card shows it: how long, the steps through the stages with the pulse on the same clock, and
/// the stages by length. The same picture opens for any night of the fourteen.
struct PAlvasNightView: View {
    let night: Night
    let pulse: NightPulse?
    /// The page says how long he slept in its own lead; the sheet says it here.
    var saysLength = true
    @Environment(\.dynamicTypeSize) private var typeSize

    private var ticks: [NightAxis.Tick] {
        guard let b = night.bedtime, let span = night.spanMin else { return [] }
        return NightAxis.ticks(bedtime: b, minutes: span)
    }

    var body: some View {
        let rows = PAlvasText.stageRows(night), steps = !rows.isEmpty && !night.hypnogram.isEmpty
        VStack(alignment: .leading, spacing: 22) {
            if saysLength { PAlvasLength(night: night) }
            if steps || pulse != nil { charts(steps) }
            if rows.isEmpty {
                // the two clock times stand here where no chart carries them
                Text([pulse == nil ? PAlvasText.times(night) : nil, "Az alvásszakaszaidat erről az éjszakáról nem látom."].compactMap { $0 }.joined(separator: " "))
                    .font(.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            } else {
                PCStageLegend(rows: rows)
            }
        }
    }

    private func charts(_ steps: Bool) -> some View {
        let marks = ticks.map(\.at)
        return VStack(alignment: .leading, spacing: 0) {
            if steps {
                PCHypnogram(segments: night.hypnogram.map { (stage: $0.stage, minutes: Double($0.minutes)) }, marks: marks)
                    .frame(height: 150)
            }
            if let pulse {
                pulseHead(pulse).padding(.top, steps ? 16 : 0).padding(.bottom, 6)
                PCNightPulse(points: pulse.points.map { (at: $0.at, bpm: $0.bpm) }, marks: marks).frame(height: 84)
                    .pChartTextCap()
            }
            if let b = night.bedtime, let w = night.wakeup { axis(b, w).padding(.top, 10) }
        }
    }

    /// The night has one average: the device's own where it sent one, the curve's otherwise.
    private func pulseHead(_ p: NightPulse) -> some View {
        let average = "átlagosan \(night.sleepingHr ?? p.average)\u{a0}ütés percenként"
        let name = Text("Pulzusod éjjel").font(.system(.subheadline, design: .rounded).weight(.medium)).foregroundStyle(PC.ink)
        let says = Text(average).font(PCFont.number(14, .regular, relativeTo: .footnote)).foregroundStyle(PC.ink2)
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 8) { name.fixedSize(); Spacer(minLength: 8); says.fixedSize() }
            VStack(alignment: .leading, spacing: 2) { name; says }.fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Pulzusod éjjel \(average)" + (p.lowest.map { ", a legalacsonyabb \(Int($0.bpm.rounded()))" } ?? ""))
    }

    /// The bed and wake times as two pills at the ends, whole hours between them.
    private func axis(_ bed: String, _ wake: String) -> some View {
        ZStack {
            GeometryReader { geo in
                ForEach(ticks, id: \.at) { t in
                    Text(t.label).font(PCFont.number(13, .regular, relativeTo: .footnote)).foregroundStyle(PC.ink3).fixedSize()
                        .position(x: geo.size.width * t.at, y: geo.size.height / 2)
                }
            }
            HStack { pill(bed); Spacer(minLength: 0); pill(wake) }
        }
        .frame(height: 28)
        .pChartTextCap()
        .accessibilityHidden(true)
    }
    private func pill(_ time: String) -> some View {
        Text(time).font(PCFont.number(14, .semibold, relativeTo: .footnote)).foregroundStyle(PC.ink).fixedSize()
            .padding(.horizontal, 10).frame(height: 28).background(Capsule().fill(.white.opacity(0.10)))
    }
}

/// A night of the chart, opened: the same picture on a sheet, with its own pulse.
struct PAlvasEjszakaSheet: View {
    let night: Night
    @Environment(NightStore.self) private var nights: NightStore?
    @Environment(\.dismiss) private var dismiss
    @State private var pulse: NightPulse?

    var body: some View {
        PCSheetPage(PAlvasText.day(night.date), onClose: { dismiss() }) {
            PCWell(padding: PCCalm.padding, radius: PC.tileRadius) { PAlvasNightView(night: night, pulse: pulse) }
        }
        .task { pulse = await nights?.pulse(of: night) }
    }
}
