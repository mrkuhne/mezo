import SwiftUI
import BoopCore
import BoopDesign

// Átépítés 7 · Keretem és kredit (`mezo-r36n9.421.24`). The area has no main page, so it wears no area hue (#274):
// white tiles on the shared ground, the action colour only, wells for what is read.

/// The clay icon each credit feature stands with (through `PCSymbol`; a symbol the set does not know stays drawn).
enum PKredit {
    static func symbol(for feature: String) -> String {
        switch feature {
        case "DEEP_ANSWER": "brain.head.profile"
        case "QUICK_ANSWER": "bubble.left.fill"
        case "BASE_AI": "sparkles"
        case "MA_REFRESH": "sun.max.fill"
        case "WEEKLY_REVIEW": "calendar"
        case "COUNCIL": "sunset.fill"
        case "NIGHT_SEARCH": "moon.stars.fill"
        case "MAIL_ITEM": "envelope.fill"
        default: "sparkles"
        }
    }

    /// The icon of a row of the planned day's credit.
    static func symbol(forDayItem key: String) -> String {
        switch key {
        case "chain-morning": "sunrise.fill"
        case "chain-evening": "moon.fill"
        case "checkins": "checklist"
        case "food": "fork.knife"
        case "training": "dumbbell.fill"
        case "perfect-day": "star.fill"
        default: "sparkles"
        }
    }
}

/// A credit amount: the drawn credit mark and the number.
struct PKreditAmount: View {
    let tenths: Int
    var size: CGFloat = 40
    var color: Color = PC.ink

    var body: some View {
        HStack(spacing: size * 0.18) {
            VKCreditGlyph(color: color, size: size * 0.55)
            Text(creditText(tenths)).font(PCFont.number(size, .semibold, relativeTo: .largeTitle)).monospacedDigit()
                .foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.6)
        }
    }
}

/// „Most” and „Utána”: the balance before and after a spend or a purchase, side by side in one well (no arrow
/// between them, `docs/IZLES.md`). `short` dims the after value when the balance is not enough.
struct PKreditBeforeAfter: View {
    let before: Int
    let after: Int
    var short = false
    let spoken: String

    var body: some View {
        PCWell(padding: 16) {
            HStack(alignment: .firstTextBaseline) {
                stat("Most", before, strong: false)
                Spacer(minLength: 12)
                stat("Utána", after, strong: !short)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private func stat(_ label: String, _ tenths: Int, strong: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).pcLabel()
            HStack(spacing: 5) {
                VKCreditGlyph(color: strong ? PC.ink : PC.ink3, size: 14)
                Text(creditText(tenths)).font(PCFont.number(strong ? 28 : 22, .semibold, relativeTo: .title2)).monospacedDigit()
                    .foregroundStyle(strong ? PC.ink : PC.ink3).lineLimit(1).minimumScaleFactor(0.6)
            }
        }
    }
}
