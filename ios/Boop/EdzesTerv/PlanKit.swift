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
let planGood = VK.better

/// The ground behind a full-screen page: the dark ground with a faint training glow at the top.
struct PlanSky: View {
    var height: CGFloat = 420
    var body: some View {
        ZStack(alignment: .top) {
            VK.ground
            LinearGradient(colors: [VK.terheles.opacity(0.22), VK.ground], startPoint: .top, endPoint: .bottom)
                .frame(height: min(height, 260))
        }
        .ignoresSafeArea()
    }
}

/// The round close button of a full-screen page.
struct PlanCloseButton: View {
    let action: () -> Void
    var body: some View {
        VKCloseButton(symbol: "chevron.left", label: "Vissza", action: action)
    }
}

struct PlanPill: View {
    let text: String
    var mono = false
    var color: Color = VK.ink2
    var mark: PlanMark.Kind? = nil
    init(_ text: String, mono: Bool = false, color: Color = VK.ink2, mark: PlanMark.Kind? = nil) {
        self.text = text; self.mono = mono; self.color = color; self.mark = mark
    }

    var body: some View {
        HStack(spacing: 5) {
            if let mark { PlanMark(mark, color: color, size: mono ? 12 : 14) }
            Text(text)
                .font(.footnote.weight(mono ? .semibold : .medium))
                .foregroundStyle(color)
                .lineLimit(1).fixedSize()
        }
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(Capsule().fill(VK.fg.opacity(0.09)))
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

struct PlanTierPill: View {
    let tier: MuscleTier
    var body: some View {
        Text(tier.hungarian)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(planTierColor(tier))
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(Capsule().fill(planTierColor(tier).opacity(0.16)))
    }
}

func planTierColor(_ tier: MuscleTier) -> Color {
    switch tier {
    case .emphasize: PlanInk.accent
    case .grow: VK.regen2
    case .maintain: VK.ink2
    }
}

struct PlanSetStepper: View {
    let value: Int
    let name: String
    let down: () -> Void
    let up: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            round("−", "Egy sorozattal kevesebb", down)
            Text("\(value)").planFont(21, .medium).foregroundStyle(VK.ink)
                .frame(minWidth: 24).contentTransition(.numericText())
            round("+", "Egy sorozattal több", up)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), \(value) sorozat")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: up()
            case .decrement: down()
            @unknown default: break
            }
        }
    }

    private func round(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button { withAnimation(.snappy) { action() } } label: {
            Text(symbol).planFont(19, .medium).foregroundStyle(VK.ink2)
                .frame(width: 44, height: 44)
                .background(Circle().fill(VK.fg.opacity(0.11)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// A half dial: the whole scale as the track, the tier's band lit on it, his number as the bead.
struct PlanArcGauge: View {
    let value: Int
    let band: WireBand
    let inside: Bool

    var body: some View {
        let top = Double(max(band.limit, value) + 2)
        GeometryReader { geo in
            let radius = min(geo.size.width / 2 - 14, geo.size.height - 14)
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height - 4)
            ZStack {
                PlanArc(from: 0, to: 1, radius: radius, center: center)
                    .stroke(VK.fg.opacity(0.09), style: StrokeStyle(lineWidth: 12, lineCap: .round))
                PlanArc(from: Double(band.low) / top, to: Double(band.high) / top, radius: radius, center: center)
                    .stroke(LinearGradient(colors: [PlanInk.accent.opacity(0.55), PlanInk.accent], startPoint: .leading, endPoint: .trailing),
                            style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .shadow(color: PlanInk.accent.opacity(0.45), radius: 8)
                Text("\(band.low)").planFont(10, .medium, design: .monospaced).foregroundStyle(VK.ink2)
                    .position(point(Double(band.low) / top, radius + 20, center))
                Text("\(band.high)").planFont(10, .medium, design: .monospaced).foregroundStyle(VK.ink2)
                    .position(point(Double(band.high) / top, radius + 20, center))
                Circle().fill(inside ? VK.fg : PlanInk.warn)
                    .frame(width: 20, height: 20)
                    .overlay(Circle().stroke(VK.ground.opacity(0.6), lineWidth: 3))
                    .shadow(color: (inside ? VK.fg : PlanInk.warn).opacity(0.6), radius: 7)
                    .position(point(Double(value) / top, radius, center))
            }
        }
        .animation(.snappy(duration: 0.45), value: value)
        .animation(.snappy(duration: 0.45), value: band)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Heti \(value) sorozat, a sáv \(band.low)–\(band.high)")
    }

    private func point(_ fraction: Double, _ radius: CGFloat, _ center: CGPoint) -> CGPoint {
        let angle = Double.pi + Double.pi * max(0, min(1, fraction))
        return CGPoint(x: center.x + radius * CGFloat(cos(angle)), y: center.y + radius * CGFloat(sin(angle)))
    }
}

private struct PlanArc: Shape {
    var from: Double
    var to: Double
    let radius: CGFloat
    let center: CGPoint

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(from, to) }
        set { from = newValue.first; to = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addArc(center: center, radius: radius, startAngle: .degrees(180 + 180 * from), endAngle: .degrees(180 + 180 * to), clockwise: false)
        return path
    }
}

/// A quiet full-screen state (loading, nothing to show, failure) on the ground.
struct PlanStateView: View {
    let title: String
    let text: String
    var mark: PlanMark.Kind = .keep
    var action: (String, () -> Void)? = nil
    var loading = false
    let onClose: () -> Void

    var body: some View {
        ZStack {
            PlanSky(height: 340)
            if loading { skeleton } else { message }
        }
    }

    /// The plan's own shape while it loads: the close button works, the title says what is coming.
    private var skeleton: some View {
        VStack(alignment: .leading, spacing: 18) {
            PlanCloseButton(action: onClose)
            Text(title).font(.title2.weight(.bold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            // the bones never push the close button off a short screen
            ScrollView { VKSkeletonList(text, heights: [170, 120, 120, 120]).padding(.bottom, 40) }
                .scrollDisabled(true).scrollClipDisabled()
        }
        .padding(.horizontal, 16).padding(.top, 8)
    }

    private var message: some View {
            VStack(alignment: .leading, spacing: 14) {
                PlanCloseButton(action: onClose)
                Spacer()
                edzesIcon(PlanMark.symbol(mark), hue: PlanInk.accent, size: 28.8).frame(width: 48, height: 48)
                // Past accessibility1 a long Hungarian word („mezociklust") breaks mid-word (spec 2026-11-27 §6.1).
                Text(title).font(.title.weight(.bold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .accessibilityAddTraits(.isHeader)
                Text(text).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                if let action {
                    VKButton(action.0, action: action.1).padding(.top, 6)
                }
                Spacer(); Spacer()
            }
            .padding(.horizontal, 24).padding(.top, 8)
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

/// What would make a plan fit, as the button says it; nil for a fix this build does not know.
func planFixTitle(_ fix: WireFix, days: Int) -> String? {
    switch fix.code {
    case "more_minutes": fix.value.map { "Legyen \($0) perc" }
    case "fewer_emphasis": "Egy izom Hangsúly helyett Építés"
    case "more_days": "Legyen \(days + 1) nap"
    default: nil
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

        /// The mark a reason pill wears, by its reason code.
        static func forReason(_ code: String) -> Kind {
            switch code {
            case "deficit_pace", "deficit_allowance", "joint_pain": .shield
            case "felt_easy": .feather
            case "reserve_left", "room_in_band", "top_of_rep_range", "above_band", "at_ceiling", "no_slot", "emphasis": .target
            case "next_plate": .weight
            case "grind", "too_much", "soreness", "soreness_cleared", "stalled": .flame
            case "tier_maintain", "deload", "deload_restore": .keep
            case "technique_week": .drop
            case "challenge": .flag
            case "sport_day": .calendar
            case "ai_suggested", "tier_change": .spark
            default: .check
            }
        }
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
        Image(systemName: Self.symbol(kind))
            .font(.system(size: size * 0.82, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
