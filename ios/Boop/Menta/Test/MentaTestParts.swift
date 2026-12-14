import SwiftUI
import BoopCore
import BoopDesign

// Page-local pieces of the Menta Test page, in the kit's voice. The numbers and words all come from the existing
// pure builders (`TestState`, `testBodyScene`); nothing here judges a value.

/// A status in the kit's tones: the builder's own words, shortened for a small chip. The tone follows the builder's
/// glyph (a ring tick or an up arrow = in range / better, an exclamation = off), never a recomputed judgement.
enum MentaTestStatus {
    static func ink(_ s: TestStatus?) -> MTInk {
        switch s?.icon {
        case "checkmark.circle.fill", "arrow.up.circle.fill": .leaf
        case "exclamationmark.circle.fill": .berry
        default: .neutral
        }
    }

    /// „Normál tartomány" → „Normál", „Még tanulom · 3/7 nap" → „Tanulom · 3/7", the rest as it is.
    static func short(_ s: TestStatus?) -> String? {
        guard let t = s?.text else { return nil }
        if t.hasPrefix("Normál") { return "Normál" }
        if t.hasPrefix("Még tanulom") { return t.replacingOccurrences(of: "Még tanulom", with: "Tanulom").replacingOccurrences(of: " nap", with: "") }
        if t.hasPrefix("A szokásosnál jobb") { return "Jobb a szokásosnál" }
        if t.hasSuffix("a szokásosnál") { return t.replacingOccurrences(of: " a szokásosnál", with: "") }
        return t
    }
}

/// „7 ó 12 p" → „7:12" (a third-width tile cannot hold the words); anything else stays as it is.
func mentaTestClock(_ words: String?) -> (value: String, unit: String?)? {
    guard let words else { return nil }
    let n = words.split(separator: " ").compactMap { Int($0) }
    guard let h = n.first else { return (words, nil) }
    let m = n.count > 1 ? n[1] : 0
    return (String(format: "%d:%02d", h, m), "ó")
}

/// Minutes as „7 ó 12 p".
func mentaTestMinutes(_ minutes: Double) -> String {
    let m = Int(minutes.rounded())
    return m % 60 == 0 ? "\(m / 60) ó" : "\(m / 60) ó \(m % 60) p"
}

/// **One trend card** of a rail: what it is, the value in the price-tag voice, how it stands against your own usual
/// range, and the shape of the last weeks. Read-only (the old page had no detail behind these cards either).
struct MentaTestTrendCard: View {
    let metric: TestState.Metric

    private static let objects: [String: String] = [
        "drop.fill": "tape", "figure.strengthtraining.traditional": "dumbbell", "heart.fill": "heart",
        "waveform.path.ecg": "watch", "lungs.fill": "mint", "drop.degreesign.fill": "glass",
        "thermometer.medium": "thermometer", "figure.run": "sneakers",
    ]

    private var name: String { metric.title.components(separatedBy: " · ").first ?? metric.title }
    private var period: String? { metric.title.components(separatedBy: " · ").dropFirst().first }
    private var ink: MTInk { MentaTestStatus.ink(metric.status) }
    private var usual: String? {
        metric.band.map { "Szokásos: \(testNum($0.lowerBound))–\(testNum($0.upperBound))" }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: MT.s2) {
            HStack(alignment: .top, spacing: MT.s2) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(MT.bodyStrong).foregroundStyle(MT.ink).lineLimit(2, reservesSpace: true)
                    if let period { Text(period).font(MT.caption).foregroundStyle(MT.ink3) }
                }
                Spacer(minLength: 0)
                MTObject(name: Self.objects[metric.icon] ?? "heart", size: 38, grounded: false)
            }
            MTPriceTag(value: metric.value, unit: metric.value == nil ? nil : metric.unit, small: true,
                       ink: metric.value == nil ? MT.ink3 : MT.ink)
            if metric.series.compactMap({ $0 }).count > 1 {
                MTSpark(values: metric.series, ink: ink, height: 44)
            } else {
                Color.clear.frame(height: 44)
            }
            if let last = metric.series.compactMap({ $0 }).last, let band = metric.band {
                let all = metric.series.compactMap { $0 } + [band.lowerBound, band.upperBound]
                let lo = all.min() ?? 0, hi = all.max() ?? 1, pad = max((hi - lo) * 0.15, 0.01)
                MTGauge(value: last, scale: (lo - pad)...(hi + pad), band: band,
                        a11y: [usual, MentaTestStatus.short(metric.status)].compactMap { $0 }.joined(separator: ", "))
            } else if let text = MentaTestStatus.short(metric.status) {
                MTChip(text: text, ink: ink)
            }
        }
        .padding(MT.s4)
        .frame(width: 184, alignment: .leading)
        .mtMilk(radius: 24)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(metric.accessibility + (usual.map { ", " + $0.lowercased() } ?? ""))
    }
}

/// The once-only offer to set the goal and the way of life (the old `TDNudgeCard`), as a Menta slab.
struct MentaTestNudge: View {
    let onStart: () -> Void
    let onLater: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: MT.s4) {
            HStack(alignment: .top, spacing: MT.s3) {
                MTAtlasMark(size: 34)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Pontosabb napi keret pár perc alatt").font(MT.sub).foregroundStyle(MT.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Hiányzik a célod vagy az életmódod. Ha végigmegyünk rajta együtt, pontosan tudom, mennyit egyél.")
                        .font(MT.body).foregroundStyle(MT.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: MT.s2) { buttons }
                VStack(spacing: MT.s2) { buttons }
            }
        }
        .padding(MT.s5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mtMilk()
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var buttons: some View {
        MTPill(title: "Beállítom", kind: .soft, symbol: nil, action: onStart)
            .accessibilityHint("Elindítja a vezetett beállítást")
        MTPill(title: "Most nem", kind: .quiet, symbol: nil, action: onLater)
            .accessibilityHint("Elrejti ezt a kártyát. A Testadatok oldalon később is beállíthatod.")
    }
}

/// A wrapping row of chips that falls back to a column when it does not fit.
struct MentaTestChips: View {
    let items: [String]
    var ink: MTInk = .berry
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: MT.s2) { ForEach(items, id: \.self) { MTChip(text: $0, ink: ink) } }
            VStack(alignment: .leading, spacing: MT.s2) { ForEach(items, id: \.self) { MTChip(text: $0, ink: ink) } }
        }
    }
}
