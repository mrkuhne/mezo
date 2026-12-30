import SwiftUI
import BoopCore
import BoopDesign

/// **„Az éjszaka részletei" in Atlas · Porcelán** (row 24b, `mezo-r36n9.421.16`): today's `SleepSheet` on the
/// approved sheet frame (`PCSheetPage`, kanon §10): the night's length as the title, the sleeping scene, the deep part
/// and the clock times as read-only wells, the stages with their legend, seven days of deep sleep, Atlas's reading.
/// `SleepSheet` shows it, so every caller of that sheet lands here.
struct PAlvasNightSheet: View {
    let brief: Brief
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    private let hue = PAlvasPage.hue

    var body: some View {
        let s = brief.day.sleep
        PCSheetPage(s.map { "\(hoursMinutes($0.totalMin)) alvás" } ?? "Nincs adat", scene: "alvas",
                    figureShown: !typeSize.isAccessibilitySize, onClose: { dismiss() }) {
            if let s {
                tiles(s)
                if let hr = s.sleepingHr { nightPulse(hr) }
                stages(s)
            } else {
                PSulyQuiet(text: "Erről az éjszakáról nincs alvásadatom. Ha az órád rögzítette, a következő frissítés után itt lesz.")
            }
            week
            verdict(brief.metric(.alvas))
        }
        .environment(\.pcSkin, .test)
    }

    // MARK: - Mély · Elalvás

    private func tiles(_ s: Brief.Sleep) -> some View {
        var deepNote = s.deepMin == nil ? "nincs szakaszadat" : "a legpihentetőbb szakasz"
        var delta: String?
        var color = PC.ink3
        if let deep = s.deepMin, let d = deepDelta(deep: deep, week: brief.day.deepSleepWeek) {
            deepNote = "a heti átlaghoz"
            delta = d == 0 ? "mint a heti átlag" : signed(d, unit: " p")
            color = d == 0 ? PC.ink2 : (d > 0 ? PC.better : PC.worse)
        }
        let columns = typeSize.isAccessibilitySize ? [GridItem(.flexible())]
            : [GridItem(.flexible(), spacing: PC.gap), GridItem(.flexible(), spacing: PC.gap)]
        return LazyVGrid(columns: columns, alignment: .leading, spacing: PC.gap) {
            well("moon.zzz.fill", title: "Mély", value: s.deepMin.map(hoursMinutes), delta: delta, deltaColor: color, note: deepNote)
            well("bed.double.fill", title: "Elalvás", value: s.bedtime, delta: nil, deltaColor: PC.ink3,
                 note: s.wakeup.map { "ébredés \($0)" } ?? "nincs időadat")
        }
    }

    private func well(_ symbol: String, title: String, value: String?, delta: String?, deltaColor: Color, note: String) -> some View {
        PCWell(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    PCGlyphSeat(symbol, hue: hue, size: 30)
                    Text(title).font(PText.label).foregroundStyle(PC.ink2)
                }
                Text(value ?? "–").font(PCFont.number(28, .semibold, relativeTo: .title))
                    .foregroundStyle(value == nil ? PC.ink3 : PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                if let delta { Text(delta).font(.caption.weight(.semibold)).foregroundStyle(deltaColor) }
                Text(note).font(.caption).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    /// The night's own pulse, when the device sent one (a ring writes it instead of a resting pulse).
    private func nightPulse(_ hr: Int) -> some View {
        PCWell(padding: 14) {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                : AnyLayout(HStackLayout(spacing: 8))
            layout {
                HStack(spacing: 8) {
                    PCGlyphSeat("waveform.path.ecg", hue: hue, size: 30)
                    Text("Éjszakai pulzus").font(PText.label).foregroundStyle(PC.ink2)
                }
                if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(hr)").font(PCFont.number(22, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                    Text("ütés/perc").font(.caption).foregroundStyle(PC.ink3)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Éjszakai pulzus, \(hr) ütés percenként")
    }

    // MARK: - Szakaszok

    private func stages(_ s: Brief.Sleep) -> some View {
        let segs = s.hypnogram.map { (stage: $0.stage, minutes: $0.minutes) }
        let legend = sleepLegend(deep: s.deepMin, rem: s.remMin, light: s.lightMin, awake: s.awakeMin, hypnogram: segs)
        let span = segs.map(\.minutes).reduce(0, +)
        return VStack(alignment: .leading, spacing: PC.gap) {
            PCCalmCard("Szakaszok", icon: "moon.fill", hue: .sleep, pressed: true, inset: true) {
                VStack(alignment: .leading, spacing: 10) {
                    if segs.isEmpty {
                        Text("Az alvásszakaszaidat erről az éjszakáról nem látom, csak a teljes időt.")
                            .font(PText.quiet).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    } else {
                        PCHypnogram(segments: segs.map { (stage: $0.stage, minutes: Double($0.minutes)) }).frame(height: 110)
                            .accessibilityElement().accessibilityLabel("Alvásszakaszok")
                        HStack {
                            ForEach(Array(axisTimes(start: s.bedtime ?? "", minutes: span, count: 4).enumerated()), id: \.offset) { i, t in
                                if i > 0 { Spacer() }
                                Text(t)
                            }
                        }
                        .font(PText.small.weight(.medium)).monospacedDigit().foregroundStyle(PC.ink3)
                        .accessibilityHidden(true)
                    }
                    if !legend.isEmpty {
                        PCStageLegend(rows: legend.map { .init(stage: $0.stage, label: $0.label, time: $0.time, share: $0.share) })
                            .padding(.top, 8)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: - Mélyalvás · 7 nap

    private var week: some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            let icon = "bed.double.fill"
            if let w = weekSeries(brief.day.deepSleepWeek) {
                PCCalmCard("Mélyalvás", icon: icon, hue: .sleep, status: "7 nap", quiet: true, pressed: true, inset: true) {
                    PCWeekBars(values: w.values, labels: weekLabels(endingOn: brief.date, count: w.values.count), hue: hue,
                               average: w.average)
                        .frame(height: 150).pChartTextCap()
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(PAlvasPage.weekSpoken(brief.day.deepSleepWeek))
                }
            } else {
                PCCalmCard("Mélyalvás", icon: icon, hue: .sleep, status: "7 nap", quiet: true, pressed: true, inset: true) {
                    Text("Ezen a héten még nincs mélyalvás-adatom.").font(PText.quiet).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: - Atlas's reading

    @ViewBuilder private func verdict(_ m: Brief.Metric) -> some View {
        if !m.sentence.isEmpty || !m.headline.isEmpty {
            PCAtlasNote(title: m.sentence.isEmpty ? nil : PScoreText.readingTitle(m.headline), text: m.sentence.isEmpty ? m.headline : m.sentence)
        }
    }
}
