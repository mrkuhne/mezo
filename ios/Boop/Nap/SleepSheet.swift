import SwiftUI
import BoopCore
import BoopDesign

/// "30p" / "1ó 30p".
func shortDuration(_ minutes: Int) -> String { minutes < 60 ? "\(minutes)p" : hoursMinutes(minutes) }

/// `count` evenly spaced clock times across a span starting at `start` ("HH:mm"); empty when `start` is unreadable.
func axisTimes(start: String, minutes: Int, count: Int) -> [String] {
    let p = start.split(separator: ":")
    guard p.count == 2, let h = Int(p[0]), let m = Int(p[1]), count > 1 else { return [] }
    return (0..<count).map { k in
        let t = ((h * 60 + m + minutes * k / (count - 1)) % 1440 + 1440) % 1440
        return String(format: "%02d:%02d", t / 60, t % 60)
    }
}

// MARK: - The sheet (spec §5.4 Alvás; S6 `mezo-r36n9.288.10`)

/// Last night: Mély / Elalvás numbers, the stages with their legend, seven days of deep sleep, Boop's sentence.
struct SleepSheet: View {
    let brief: Brief

    /// The shared door (row 24b, `mezo-r36n9.421.16`): every caller („Az éjszaka részletei" on the Alvás page, a tappable
    /// phrase on another page) gets the Porcelán sheet.
    var body: some View {
        PAlvasNightSheet(brief: brief)
    }

}
