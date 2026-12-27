import SwiftUI
import BoopCore
import BoopDesign

// Shared pieces of the block builder and the weekly review (mezo-r36n9.83), now in the Világos look (S6 step 10d):
// the feature's marks as SF Symbols, pills, the set stepper, the half dial, the ground behind a full-screen page.
// No emoji.

/// Kept for the old kit's body map and the callers that still pass a hue; the page itself wears `PlanInk`.
let planHue = Hue.mozgas
/// Still read by the Mezociklus and Éves terv pages outside this step; same colours as `PlanInk`.
let planWarn = VK.terheles2

func planTierColor(_ tier: MuscleTier) -> Color {
    switch tier {
    case .emphasize: PlanInk.accent
    case .grow: VK.regen2
    case .maintain: VK.ink2
    }
}

/// The failure in his words.
func planErrorText(_ error: PlanFetchError) -> String {
    switch error {
    case .offline: "Most nincs net. Amint visszajön, újra megpróbálhatod."
    case .unauthorized: "Lejárt a bejelentkezésed. Lépj be újra."
    case .notFound: "Ezt a mezociklust már nem találom."
    case .rejected: "A szerver ezt így nem fogadta el."
    case .conflict("SEASON_REQUIRED"): "Mezociklust csak futó Rutinban indíthatsz. A Ma oldalon építhetsz egyet."
    case .conflict: "Ez közben lezárult, ezért nem változott."
    case .dayWorkoutRunning: "Ezen a napon most fut az edzésed — gyakorlatot hozzáadni, cserélni vagy törölni utána lehet. A sorrend és a beállítások most is mennek."
    case .server: "Valami elakadt a szerveren. Próbáld újra kicsit később."
    }
}
// MARK: - The new-block intake's sentences (mezo-r36n9.113)

/// How a „why" line reads: a good fact, a neutral one, a warning.
enum PlanTone: Equatable {
    case good, neutral, warn
    var color: Color {
        switch self {
        case .good: PlanInk.good
        case .neutral: VK.ink2
        case .warn: PlanInk.warn
        }
    }
    var mark: PlanMark.Kind {
        switch self {
        case .good: .check
        case .neutral: .keep
        case .warn: .flame
        }
    }
}

/// A candidate's reason code in his words; nil for a code this build does not know (no line is shown).
func planReasonLine(_ reason: WireReason, target: Int) -> (tone: PlanTone, text: String)? {
    switch reason.code {
    case "fits_time":
        guard let v = reason.value else { return nil }
        return (.good, "Belefér a \(target) percbe: a leghosszabb nap kb. \(v) perc.")
    case "freq_2x": return (.good, "Minden izom hetente kétszer kap kemény sorozatot.")
    case "freq_high":
        guard let v = reason.value else { return nil }
        return (.good, "Minden izom hetente \(v)×, naponta kevés sorozattal.")
    // „more_warmups" is deliberately silent: the app never talks about warm-ups (owner, 2026-11-25).
    default: return nil
    }
}

/// Why a tier raise is not possible now; nil when it is.
func planRaiseText(_ check: RaiseCheck, emphasizeMax: Int) -> String? {
    switch check {
    case .ok: nil
    case .emphasizeFull: "Már \(emphasizeMax) izom van Hangsúlyon — előbb vegyél le egyet."
    case .noRoom(let minutes, let days): "Ez már nem fér a heti \(days) × \(minutes) percbe. Vegyél le egy izmot Tartásra, vagy adj hozzá időt."
    }
}

/// The weekday's one- or three-letter label on the week strip (0 = Monday).
let planWeekdayShort = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]

/// 0 = Monday, from a day token (`Hét`, `Kedd`, `Csü`…); nil for a token this build does not know.
func planWeekdayIndex(_ token: String) -> Int? {
    ["hét": 0, "ked": 1, "sze": 2, "csü": 3, "pén": 4, "szo": 5, "vas": 6][String(token.prefix(3)).lowercased()]
}

/// „hétfőn", „kedden"… — the day with its suffix, for a sentence (0 = Monday).
func planWeekdayOn(_ index: Int) -> String {
    ["hétfőn", "kedden", "szerdán", "csütörtökön", "pénteken", "szombaton", "vasárnap"][safe: index] ?? ""
}

/// The feature's marks, as SF Symbols — so nothing here is an emoji or a hand-drawn glyph any more.
struct PlanMark: View {
    enum Kind {
        case sets, weight, reps, calendar, check, keep, spark, target, feather, shield, flame, drop, myo, partials, flag, timer

    }

    /// The SF Symbol of a mark.
    static func symbol(_ kind: Kind) -> String {
        switch kind {
        case .sets: "list.number"
        case .weight: "dumbbell.fill"
        case .reps: "repeat"
        case .calendar: "calendar"
        case .check: "checkmark"
        case .keep: "equal"
        case .spark: "sparkles"
        case .target: "scope"
        case .feather: "leaf.fill"
        case .shield: "shield.fill"
        case .flame: "flame.fill"
        case .drop: "chart.line.downtrend.xyaxis"
        case .myo: "smallcircle.filled.circle"
        case .partials: "arrow.up.and.down"
        case .flag: "flag.fill"
        case .timer: "timer"
        }
    }

    let kind: Kind
    let color: Color
    let size: CGFloat
    init(_ kind: Kind, color: Color, size: CGFloat = 18) { self.kind = kind; self.color = color; self.size = size }

    var body: some View {
        PCSymbol(Self.symbol(kind))
            .font(.system(size: size * 0.82, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
