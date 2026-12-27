import SwiftUI
import BoopCore
import BoopDesign

// The new-block flow (mezo-r36n9.113), ported from the approved spike (`spike/boop-eves-terv`, screens 2–3b): Alapok
// (length, session minutes, the season's days, the muscle tiers with the heti keret) → Jelöltek (1–3 flawless split
// candidates, or the closest one with what would make it fit) → „Ezzel kezdem". Every number is the server's
// (`NewBlockModel`). Presented by the Edzés room at page level (boop-ios.md §9); after the block is created the room
// opens the builder on it.

struct UjBlokkBlocked: Equatable {
    let muscle: String
    let text: String
}

// MARK: - Shared pieces of the flow (the spike's ET* pieces), in the Világos look (S6 step 10e)

/// One „why" line: a mark in the tone's colour and the sentence.
struct UjBlokkWhyLine: View {
    let tone: PlanTone
    let text: String
    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            PlanMark(tone.mark, color: tone.color, size: 14).padding(.top, 2)
            Text(text).font(.footnote).foregroundStyle(tone == .warn ? PlanInk.warn : (tone == .good ? VK.ink : VK.ink2))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The week as seven columns: each training day's minutes as a bar against the limit line, rest days as a dash.
struct UjBlokkDayBars: View {
    /// Minutes per weekday (0 = Monday … 6), nil = rest day.
    let minutes: [Int?]
    let limit: Int
    /// The scale's top: the limit or the longest day, whichever is higher, plus a tenth — a 90-minute limit still reads.
    private var top: CGFloat { CGFloat(max(limit, minutes.compactMap { $0 }.max() ?? 0)) * 1.1 }

    var body: some View {
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(Array(minutes.enumerated()), id: \.offset) { i, m in
                VStack(spacing: 5) {
                    if let m {
                        Text("\(m)").font(.caption.weight(.medium)).monospacedDigit().foregroundStyle(m > limit ? PlanInk.warn : VK.ink)
                            .lineLimit(1).fixedSize()
                    }
                    ZStack(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 4).fill(VK.fg.opacity(0.06)).frame(height: 44)
                        if let m {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(m > limit ? PlanInk.warn.opacity(0.9) : PlanInk.fill.opacity(0.6))
                                .frame(height: max(6, 44 * CGFloat(m) / top))
                        }
                    }
                    .frame(height: 44)
                    Text(planWeekdayShort[i]).font(.caption2.weight(.semibold))
                        .foregroundStyle(m == nil ? VK.ink3 : VK.ink2).lineLimit(1).fixedSize()
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(m.map { "\(planWeekdayShort[i]): kb. \($0) perc" } ?? "\(planWeekdayShort[i]): pihenőnap")
            }
        }
        .overlay(alignment: .bottom) {
            // The limit line across the bars, at the limit's height above the bars' floor (day label 12 + spacing 5).
            Rectangle().fill(VK.ink2)
                .frame(height: 1)
                .mask(HStack(spacing: 3) { ForEach(0..<40, id: \.self) { _ in Rectangle().frame(width: 4) } })
                .padding(.bottom, 17 + 44 * CGFloat(limit) / top)
                .accessibilityHidden(true)
        }
        .padding(.top, 4)
    }

    /// A candidate's week: each evaluated day's minutes on its weekday.
    static func minutes(_ evaluation: WireEvaluation) -> [Int?] {
        var out = [Int?](repeating: nil, count: 7)
        for d in evaluation.days where d.minutesEstimate > 0 {
            if let i = planWeekdayIndex(d.day) { out[i] = d.minutesEstimate }
        }
        return out
    }
}

extension WireCandidate {
    /// The longest session of the week, in minutes.
    var longest: Int { evaluation.days.map(\.minutesEstimate).max() ?? 0 }
    /// „felső · alsó · felső · alsó" — the day types in week order, when the template names them; „minden nap: teljes
    /// test" when every day is the same.
    var dayLine: String? {
        let types = (template.json["days"]?.array ?? []).compactMap { $0["type"]?.string?.lowercased() }
        if types.isEmpty { return nil }
        // Every day the same (full body): say it once.
        if Set(types).count == 1, types.count > 1 { return "minden nap: \(types[0])" }
        return types.joined(separator: " · ")
    }
}
