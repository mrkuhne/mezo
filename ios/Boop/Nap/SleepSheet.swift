import SwiftUI
import BoopCore
import BoopDesign

// MARK: - The words and numbers of the sleep sheet

/// One legend row: stage 0 awake · 1 REM · 2 light · 3 deep.
struct SleepLegendRow: Equatable { let stage: Int, label: String, time: String, share: Double }

private let stageLabels = ["Ébren", "REM", "Könnyű", "Mély"]

/// "30p" / "1ó 30p".
func shortDuration(_ minutes: Int) -> String { minutes < 60 ? "\(minutes)p" : hoursMinutes(minutes) }

/// The legend from the stage minutes the server sent; where all of them are missing, from the hypnogram. A stage with
/// no minutes is left out; shares are of the stages shown.
func sleepLegend(deep: Int?, rem: Int?, light: Int?, awake: Int?, hypnogram: [(stage: Int, minutes: Int)]) -> [SleepLegendRow] {
    var minutes: [Int?] = [awake, rem, light, deep]
    if minutes.allSatisfy({ $0 == nil }) {
        let sums = Dictionary(grouping: hypnogram, by: \.stage).mapValues { $0.map(\.minutes).reduce(0, +) }
        minutes = (0..<4).map { sums[$0] }
    }
    let total = minutes.compactMap { $0 }.reduce(0, +)
    guard total > 0 else { return [] }
    return (0..<4).compactMap { st in
        guard let m = minutes[st], m > 0 else { return nil }
        return SleepLegendRow(stage: st, label: stageLabels[st], time: shortDuration(m), share: Double(m) / Double(total))
    }
}

/// `count` evenly spaced clock times across a span starting at `start` ("HH:mm"); empty when `start` is unreadable.
func axisTimes(start: String, minutes: Int, count: Int) -> [String] {
    let p = start.split(separator: ":")
    guard p.count == 2, let h = Int(p[0]), let m = Int(p[1]), count > 1 else { return [] }
    return (0..<count).map { k in
        let t = ((h * 60 + m + minutes * k / (count - 1)) % 1440 + 1440) % 1440
        return String(format: "%02d:%02d", t / 60, t % 60)
    }
}

// MARK: - The sheet (spec §5.4 Alvás; new look S6 `mezo-r36n9.288.10`)

/// Last night: Mély / Elalvás numbers, the stages with their legend, seven days of deep sleep, Boop's sentence.
struct SleepSheet: View {
    let brief: Brief

    /// The shared door (row 24b, `mezo-r36n9.421.16`): with the switch on the sheet is the Porcelán one, from every
    /// caller („Az éjszaka részletei" on the Alvás page, a tappable phrase on an old page).
    var body: some View {
        if PCLook.on {
            PAlvasNightSheet(brief: brief)
        } else {
            sheet
        }
    }

    private var sheet: some View {
        let s = brief.day.sleep
        return VKSheetFrame(tone: .alvas, eyebrow: "Alvás · ma éjjel", title: s.map { "\(hoursMinutes($0.totalMin)) alvás" } ?? "Nincs adat", scene: "alvas") {
            if let s {
                tiles(s)
                if let hr = s.sleepingHr {
                    VKValueCard(icon: "waveform.path.ecg", title: "Éjszakai pulzus", value: "\(hr)", unit: "ütés/perc", delta: nil,
                                deltaColor: VK.ink3, note: "az alvásod alatti átlag")
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Éjszakai pulzus, \(hr) ütés percenként")
                }
                stages(s)
            } else {
                VKNote(icon: "moon.zzz", title: "Az éjszaka",
                       line: "Erről az éjszakáról nincs alvásadatom. Ha az órád rögzítette, a következő frissítés után itt lesz.")
            }
            week
            verdict(brief.metric(.alvas))
        }
    }

    private func tiles(_ s: Brief.Sleep) -> some View {
        let deepNote: String
        var delta: String?
        var color = VK.ink3
        if let deep = s.deepMin, let d = deepDelta(deep: deep, week: brief.day.deepSleepWeek) {
            deepNote = "a heti átlaghoz"
            delta = d == 0 ? "mint a heti átlag" : signed(d, unit: " p")
            color = d == 0 ? VK.ink2 : (d > 0 ? VK.better : VK.worse)
        } else {
            deepNote = s.deepMin == nil ? "nincs szakaszadat" : "a legpihentetőbb szakasz"
        }
        return HStack(alignment: .top, spacing: 12) {
            VKValueCard(icon: "moon.zzz.fill", title: "Mély", value: s.deepMin.map(hoursMinutes), unit: "", delta: delta,
                        deltaColor: color, note: deepNote)
            VKValueCard(icon: "bed.double.fill", title: "Elalvás", value: s.bedtime, unit: "", delta: nil, deltaColor: VK.ink3,
                        note: s.wakeup.map { "ébredés \($0)" } ?? "nincs időadat")
        }
    }

    private func stages(_ s: Brief.Sleep) -> some View {
        let segs = s.hypnogram.map { (stage: $0.stage, minutes: $0.minutes) }
        let legend = sleepLegend(deep: s.deepMin, rem: s.remMin, light: s.lightMin, awake: s.awakeMin, hypnogram: segs)
        let span = segs.map(\.minutes).reduce(0, +)
        return VKCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Szakaszok").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                if segs.isEmpty {
                    Text("Az alvásszakaszaidat erről az éjszakáról nem látom, csak a teljes időt.")
                        .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                } else {
                    VKHypnogram(segments: segs.map { (stage: $0.stage, minutes: Double($0.minutes)) }).frame(height: 110)
                        .accessibilityLabel("Alvásszakaszok")
                    HStack {
                        ForEach(Array(axisTimes(start: s.bedtime ?? "", minutes: span, count: 4).enumerated()), id: \.offset) { i, t in
                            if i > 0 { Spacer() }
                            Text(t)
                        }
                    }
                    .font(.caption.weight(.medium)).monospacedDigit().foregroundStyle(VK.ink3)
                }
                if !legend.isEmpty {
                    VKHypnogramLegend(rows: legend.map { .init(stage: $0.stage, label: $0.label, time: $0.time, share: $0.share) })
                        .padding(.top, 8)
                }
            }
        }
    }

    private var week: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Mélyalvás · 7 nap").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                if let w = weekSeries(brief.day.deepSleepWeek) {
                    VKWeekBars(values: w.values, labels: weekLabels(endingOn: brief.date, count: w.values.count), unit: "p",
                               hue: VK.alvas2, average: w.average)
                        .frame(height: 150)
                } else {
                    Text("Ezen a héten még nincs mélyalvás-adatom.").font(.subheadline).foregroundStyle(VK.ink2)
                }
            }
        }
    }

    @ViewBuilder private func verdict(_ m: Brief.Metric) -> some View {
        if !m.sentence.isEmpty || !m.headline.isEmpty {
            VKCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        VKBoopDot(size: 26)
                        Text(m.headline.isEmpty ? "Boop" : m.headline).font(.headline).foregroundStyle(VK.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !m.sentence.isEmpty {
                        Text(m.sentence).font(.body).lineSpacing(3).foregroundStyle(VK.ink.opacity(0.88))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .accessibilityElement(children: .combine)
        }
    }
}
