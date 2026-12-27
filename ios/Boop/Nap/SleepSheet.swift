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
        PAlvasNightSheet(brief: brief)
    }

}
