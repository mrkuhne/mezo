import SwiftUI
import BoopCore
import BoopDesign

// Boop's weekly prediction (mezo-r36n9.457): the Monday block (last week closed + this week's new one) shared by the Ma
// card and the day's card sheet, and the „Hasznos volt?” row shared with the Szakértők page.

/// „Hasznos volt?” — a row of its own under a resolved weekly prediction, never read as the Bejött / Nem jött be verdict.
/// The chosen answer is filled; the other stays tappable (a change of mind overwrites).
struct SzFeedbackRow: View {
    let answer: SzFeedback?
    let onAnswer: (SzFeedback) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(answer == nil ? "Hasznos volt ez a jóslat?" : "Köszönöm, ezt figyelembe veszem a következő héten.")
                .font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { chip(.up); chip(.down); Spacer(minLength: 0) }
                VStack(alignment: .leading, spacing: 8) { chip(.up); chip(.down) }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func chip(_ f: SzFeedback) -> some View {
        let chosen = answer == f
        let title = f == .up ? "Hasznos" : "Nem hasznos"
        return Button { onAnswer(f) } label: {
            Text(title).font(.subheadline.weight(.semibold))
                .foregroundStyle(chosen ? VK.ground : VK.ink)
                .padding(.horizontal, 16).frame(minHeight: 44)
                .background(Capsule().fill(chosen ? AnyShapeStyle(VK.fg) : AnyShapeStyle(Color.black.opacity(0.25))))
                .overlay(Capsule().strokeBorder(VK.fg.opacity(chosen ? 0 : 0.18)))
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(chosen ? .isSelected : [])
        .accessibilityHint("Boop a következő heti jóslatnál figyelembe veszi")
    }
}

/// The Monday block: „Múlt hét” (closed, with the feedback row) over „Ezen a héten” (the new threshold, big).
/// Either half may be missing.
struct SzWeeklyBlock: View {
    let card: SzCardData
    /// The answer he gave on this screen, ahead of the card's stored one.
    var feedback: SzFeedback? = nil
    var onFeedback: (String, SzFeedback) -> Void = { _, _ in }
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 14 : 16) {
            if let r = card.result { resultHalf(r) }
            if card.result != nil, card.prediction != nil {
                Rectangle().fill(VK.fg.opacity(0.12)).frame(height: 1)
            }
            if let p = card.prediction { predictionHalf(p) }
        }
    }

    @ViewBuilder private func resultHalf(_ r: SzWeeklyHalf) -> some View {
        let hit = r.hit == true
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("Múlt hét").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                Text(hit ? "Bejött" : "Nem jött be").font(.subheadline.weight(.bold))
                    .foregroundStyle(hit ? VK.ground : VK.ink)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Capsule().fill(hit ? AnyShapeStyle(SzExpertKey.boop.light) : AnyShapeStyle(Color.black.opacity(0.3))))
            }
            .accessibilityElement(children: .combine)
            if let s = r.sentence {
                Text("„\(s)”").font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                    .fixedSize(horizontal: false, vertical: true).padding(.trailing, compact ? 92 : 56)
            }
            if let note = r.note {
                Label(note, systemImage: hit ? "checkmark.circle.fill" : "xmark.circle")
                    .font(.subheadline.weight(.medium)).foregroundStyle(hit ? SzExpertKey.boop.light : VK.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            SzFeedbackRow(answer: feedback ?? r.feedback) { onFeedback(r.predictionId, $0) }
                .padding(.top, 2)
        }
    }

    @ViewBuilder private func predictionHalf(_ p: SzWeeklyHalf) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(card.result == nil ? "Ezen a héten" : "Ezen a héten jósolok").font(.footnote.weight(.semibold))
                .foregroundStyle(VK.ink2)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(p.value ?? "").font(.system(size: compact ? 44 : 54, weight: .bold, design: .rounded))
                    .monospacedDigit().foregroundStyle(VK.ink).lineLimit(1).minimumScaleFactor(0.6).layoutPriority(1)
                if let unit = p.metricLabel {
                    Text(unit).font(.title3.weight(.medium)).foregroundStyle(VK.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(szSpokenThreshold(p.value, p.metricLabel))
            if let s = p.sentence {
                Text("„\(s)”").font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            let line = [p.baseline, p.note].compactMap { $0 }.joined(separator: " · ")
            if !line.isEmpty {
                Label(line, systemImage: "clock").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// „> 7” + „óra alvás · heti átlag” read as „több mint 7 óra alvás, heti átlag” (VoiceOver would say the raw symbol).
func szSpokenThreshold(_ value: String?, _ unit: String?) -> String {
    var v = (value ?? "").trimmingCharacters(in: .whitespaces)
    if v.hasPrefix(">") { v = "több mint " + v.dropFirst().trimmingCharacters(in: .whitespaces) }
    else if v.hasPrefix("<") { v = "kevesebb mint " + v.dropFirst().trimmingCharacters(in: .whitespaces) }
    let u = (unit ?? "").replacingOccurrences(of: " · ", with: ", ")
    return [v, u].filter { !$0.isEmpty }.joined(separator: " ")
}
