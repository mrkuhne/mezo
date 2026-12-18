import SwiftUI
import BoopCore
import BoopDesign

// Atlas's weekly prediction in Porcelán (A2, mezo-r36n9.421.4; the feature: mezo-r36n9.457). The same card data and
// feedback call as the old Monday block (`SzWeeklyBlock`); only the look is Porcelán: last week's verdict and the
// „Hasznos / Nem hasznos" choice on top, this week's threshold as the big number in a pressed-in well under it.

/// The Monday block. Either half may be missing.
struct PSzWeeklyBlock: View {
    let card: SzCardData
    var hue: PCHue = .sky
    var onFeedback: (String, SzFeedback) -> Void = { _, _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let r = card.result { resultHalf(r) }
            if card.result != nil, card.prediction != nil {
                Rectangle().fill(PC.hairline).frame(height: 1).accessibilityHidden(true)
            }
            if let p = card.prediction { predictionHalf(p) }
        }
    }

    // MARK: - Last week

    @ViewBuilder private func resultHalf(_ r: SzWeeklyHalf) -> some View {
        let hit = r.hit == true
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("Múlt hét").pcLabel()
                // the verdict is a small good / quiet mark, never a coloured card
                HStack(spacing: 5) {
                    Image(systemName: hit ? "checkmark" : "xmark").font(.caption.weight(.bold)).accessibilityHidden(true)
                    Text(hit ? "Bejött" : "Nem jött be").font(.system(.subheadline, design: .rounded).weight(.semibold))
                }
                .foregroundStyle(hit ? PC.better : PC.ink2)
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(Capsule().fill(hit ? PC.better.opacity(0.14) : PC.well))
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Múlt heti jóslat: \(hit ? "bejött" : "nem jött be")")
            if let s = r.sentence {
                Text("„\(s)”").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let note = r.note {
                Text(note).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            PSzFeedbackRow(answer: r.feedback) { onFeedback(r.predictionId, $0) }
        }
    }

    // MARK: - This week

    @ViewBuilder private func predictionHalf(_ p: SzWeeklyHalf) -> some View {
        PCWell(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text(card.result == nil ? "Ezen a héten" : "Ezen a héten jósolok").pcLabel()
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(p.value ?? "").font(PCFont.number(40, .semibold, relativeTo: .largeTitle))
                        .monospacedDigit().foregroundStyle(hue.text).lineLimit(1).minimumScaleFactor(0.6).layoutPriority(1)
                    if let unit = p.metricLabel {
                        Text(unit).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(szSpokenThreshold(p.value, p.metricLabel))
                if let s = p.sentence {
                    Text("„\(s)”").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                let line = [p.baseline, p.note].compactMap { $0 }.joined(separator: " · ")
                if !line.isEmpty {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        PCSymbol("clock", weight: .regular).foregroundStyle(PC.ink3).accessibilityHidden(true)
                        Text(line).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                    .font(PCFont.footnote)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// „Hasznos volt ez a jóslat?" — two choice chips; the chosen one turns the action colour, the other stays tappable
/// (a change of mind overwrites). After an answer the question becomes the thank-you line.
struct PSzFeedbackRow: View {
    let answer: SzFeedback?
    let onAnswer: (SzFeedback) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(answer == nil ? "Hasznos volt ez a jóslat?" : "Köszönöm, ezt figyelembe veszem a következő héten.")
                .font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.ink2)
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { chip(.up); chip(.down); Spacer(minLength: 0) }
                VStack(alignment: .leading, spacing: 8) { chip(.up); chip(.down) }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func chip(_ f: SzFeedback) -> some View {
        PCChip(f == .up ? "Hasznos" : "Nem hasznos", selected: answer == f) { onAnswer(f) }
            .accessibilityHint("Atlas a következő heti jóslatnál figyelembe veszi")
    }
}
