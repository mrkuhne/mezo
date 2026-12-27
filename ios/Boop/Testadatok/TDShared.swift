import SwiftUI
import BoopCore
import BoopDesign

// Testadatok és célok (Boop, `mezo-r36n9.288.29`, spec docs/superpowers/specs/2026-12-08-boop-testadatok-design.md §6):
// the words, the small pure helpers and the shared pieces of the page, the guided setup, the Monday card and the
// Heti tanulás page. The look is the approved spike's (`spike/boop-testadatok` @ 7bb61b3dd), wired to `TestadatokStore`.

// MARK: - Choices in his words

/// Ülő · Vegyes · Fizikai — the day without training (`activityLevel` DESK · MIXED · PHYSICAL).
enum TDActivity: String, CaseIterable, Identifiable {
    case desk = "DESK", mixed = "MIXED", physical = "PHYSICAL"
    var id: String { rawValue }
    var title: String { switch self { case .desk: "Ülő"; case .mixed: "Vegyes"; case .physical: "Fizikai" } }
    var line: String {
        switch self {
        case .desk: "Íróasztal, autó, kevés gyaloglás"
        case .mixed: "Sokat állsz vagy jársz napközben"
        case .physical: "Egész nap mozgásban, emelsz, cipelsz"
        }
    }
    var art: String { switch self { case .desk: "ikon-text"; case .mixed: "ikon-steps"; case .physical: "ikon-load" } }
    var symbol: String { switch self { case .desk: "chair.fill"; case .mixed: "figure.walk"; case .physical: "figure.strengthtraining.traditional" } }
    var level: Int { switch self { case .desk: 1; case .mixed: 2; case .physical: 3 } }
}

/// Fogyás · Tartás · Tömegnövelés (`trajectory` cut · maintain · bulk).
enum TDTrajectory: String, CaseIterable, Identifiable {
    case cut, maintain, bulk
    var id: String { rawValue }
    var title: String { switch self { case .cut: "Fogyás"; case .maintain: "Tartás"; case .bulk: "Tömegnövelés" } }
    var line: String {
        switch self {
        case .cut: "Lassan, izomvesztés nélkül le"
        case .maintain: "Maradjon, ahol most van"
        case .bulk: "Óvatosan fel, főleg izomként"
        }
    }
    var art: String { switch self { case .cut: "ikon-body-fat"; case .maintain: "ikon-target"; case .bulk: "edzes-dumbbell" } }
    var symbol: String { switch self { case .cut: "arrow.down.right"; case .maintain: "equal"; case .bulk: "arrow.up.right" } }
}

/// The tempo a saved draft carries: the matching named tempo, or nil when the pace is his own (kg a week).
func tdTempo(of draft: EvadDraft) -> TDTempo? {
    guard let rate = draft.ratePctPerWeek else { return nil }
    return TDTempo.allCases.first { t in t.rate(trajectory: draft.trajectory).map { abs($0 - rate) < 0.001 } ?? false }
}

/// The once-only nudge for an existing user without a goal or an activity level: shown until he answers it, per account.
enum TDNudge {
    static func key(_ user: UUID) -> String { "testadatok.nudge.done.\(user.uuidString)" }
    /// `seasonKnown`: the season read has answered live — a failed read must not read as "no goal".
    static func shouldShow(profile: TDProfile?, hasGoal: Bool, seasonKnown: Bool = true, loaded: Bool, offline: Bool,
                           done: Bool) -> Bool {
        guard loaded, !offline, !done, let profile else { return false }
        return (!hasGoal && seasonKnown) || profile.activityLevel == nil
    }
}

// MARK: - Numbers and dates

func tdKcal(_ v: Int) -> String {
    let f = NumberFormatter(); f.numberStyle = .decimal; f.groupingSeparator = "\u{202F}"; f.locale = Locale(identifier: "hu_HU")
    return f.string(from: NSNumber(value: v)) ?? "\(v)"
}
func tdSigned(_ v: Int) -> String { v == 0 ? "0" : (v > 0 ? "+" : "−") + tdKcal(abs(v)) }
func tdKg(_ v: Double, digits: Int = 1) -> String { String(format: "%.\(digits)f", v).replacingOccurrences(of: ".", with: ",") }

private let tdCalendar: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = .current; return c }()

/// `YYYY-MM-DD` → a local noon date.
func tdDate(_ s: String) -> Date? {
    let p = s.prefix(10).split(separator: "-").compactMap { Int($0) }
    guard p.count == 3 else { return nil }
    return tdCalendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))
}
func tdDayString(_ d: Date) -> String {
    let c = tdCalendar.dateComponents([.year, .month, .day], from: d)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
}
func tdDateText(_ d: Date, year: Bool = true) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: "hu_HU"); f.dateFormat = year ? "y. MMM d." : "MMM d."
    return f.string(from: d)
}
func tdDateText(_ s: String, year: Bool = true) -> String { tdDate(s).map { tdDateText($0, year: year) } ?? s }
func tdTime(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: "hu_HU"); f.dateFormat = "H:mm"
    return f.string(from: d)
}
/// `HH:mm` → today at that time.
func tdClock(_ s: String?) -> Date? {
    guard let s else { return nil }
    let p = s.split(separator: ":").compactMap { Int($0) }
    guard p.count >= 2 else { return nil }
    return tdCalendar.date(bySettingHour: p[0], minute: p[1], second: 0, of: Date())
}
func tdClockString(_ d: Date) -> String {
    let c = tdCalendar.dateComponents([.hour, .minute], from: d)
    return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
}
func tdAge(_ birth: Date) -> Int { tdCalendar.dateComponents([.year], from: birth, to: Date()).year ?? 0 }
func tdNeedText(_ minutes: Int) -> String { "\(minutes / 60) ó \(minutes % 60) p" }
func tdWeekRange(_ start: String) -> String {
    guard let s = tdDate(start), let e = tdCalendar.date(byAdding: .day, value: 6, to: s) else { return start }
    return "\(tdDateText(s, year: false)) – \(tdDateText(e, year: false))"
}

/// What a failed body-data or day-mark call says to him.
func tdErrorText(_ e: PlanFetchError) -> String {
    switch e {
    case .offline: "Ehhez internet kell. Próbáld újra, ha lesz net."
    case .unauthorized: "Lejárt a belépésed. Lépj be újra."
    case .rejected(let code) where code == TestadatokStore.profileIncomplete: "Előbb add meg az alapadatokat: nemet, születési dátumot és magasságot."
    case .rejected: "A szerver ezt így nem fogadta el. Nézd át az adatokat."
    case .conflict: "Ezen a napon nincs felírt evés, ezért nem jelölhető."
    case .notFound: "Ezt most nem találom a szerveren."
    case .dayWorkoutRunning: "Épp fut az edzésed. Ha végeztél, próbáld újra."
    case .server: "A szerver most nem válaszolt rendesen. Próbáld újra."
    }
}

// MARK: - The learning week's words

extension TDDayKind {
    var word: String {
        switch self {
        case .good: "Jó nap"
        case .unlogged: "Kihagyva: nem írtál fel"
        case .suspicious: "Kihagyva: szokatlanul kevés"
        case .markedIncomplete: "Hiányosnak jelölted"
        case .confirmedComplete: "Teljesnek jelölted"
        }
    }
    var short: String {
        switch self {
        case .good: "Jó nap"
        case .unlogged: "Nincs adat"
        case .suspicious: "Kevés"
        case .markedIncomplete: "Hiányos"
        case .confirmedComplete: "Teljes"
        }
    }
    var counts: Bool { self == .good || self == .confirmedComplete }
    var symbol: String {
        switch self {
        case .good, .confirmedComplete: "checkmark"
        case .unlogged: "minus"
        case .suspicious: "exclamationmark"
        case .markedIncomplete: "xmark"
        }
    }
    var color: Color {
        switch self {
        case .good, .confirmedComplete: VK.better
        case .unlogged: VK.ink3
        case .suspicious: VK.terheles
        case .markedIncomplete: VK.worse
        }
    }
    /// Why it was judged so, in generic words (the server keeps its reference to itself).
    var why: String {
        switch self {
        case .suspicious: "Szokatlanul kevés a szokásos napjaidhoz képest, ezért kihagytam a tanulásból."
        case .good: "Hasonló a szokásos napjaidhoz, ezért beszámítottam."
        case .confirmedComplete: "Teljesnek jelölted, ezért beszámítottam."
        case .markedIncomplete: "Hiányosnak jelölted, ezért kihagytam a tanulásból."
        case .unlogged: "Nem írtál fel semmit, ezért kihagytam."
        }
    }
}

// MARK: - Shared pieces

/// „Ehhez internet kell" / the age of what is shown — one quiet line.
struct TDOfflineLine: View {
    let text: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "wifi.slash").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2).accessibilityHidden(true)
            Text(text).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background { VKGlass(radius: 16) }
        .accessibilityElement(children: .combine)
    }
}

/// An error line inside a sheet or a card: the warning sign in the alarm colour, the words in ink.
struct TDErrorLine: View {
    let text: String
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").font(.footnote).foregroundStyle(VK.worse).accessibilityHidden(true)
            Text(text).font(.footnote).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The level bars an activity card draws (1–3 lit).
struct TDLevelBars: View {
    let level: Int
    let hue: Color
    var body: some View {
        HStack(alignment: .bottom, spacing: 4) {
            ForEach(1...3, id: \.self) { i in
                RoundedRectangle(cornerRadius: 3).fill(i <= level ? hue : VK.track)
                    .frame(width: 8, height: CGFloat(8 + i * 7))
                    .shadow(color: i <= level ? hue.opacity(0.5) : .clear, radius: 4)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A choice card used by the wizard and the editors: 3D icon, title, line, the lit state.
struct TDChoiceCard<Extra: View>: View {
    let art: String
    let symbol: String
    let hue: Color
    let title: String
    let line: String
    let on: Bool
    var disabled = false
    let action: () -> Void
    @ViewBuilder var extra: Extra
    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 14) {
                VKGlossIcon(symbol: symbol, hue: hue, size: 22, art: art).frame(width: 46, height: 46)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline).foregroundStyle(VK.ink)
                    Text(line).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    extra
                }
                Spacer(minLength: 4)
                PCSymbol(on ? "checkmark.circle.fill" : "circle")
                    .font(.title2).foregroundStyle(on ? hue : VK.ink3).accessibilityHidden(true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { VKGlass(radius: 20) }
            .vkTint(hue, at: .leading, strength: on ? 0.26 : 0.08, radius: 20)
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(on ? hue : .clear, lineWidth: 2))
            .opacity(disabled ? 0.6 : 1)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
}

extension TDChoiceCard where Extra == EmptyView {
    init(art: String, symbol: String, hue: Color, title: String, line: String, on: Bool, disabled: Bool = false,
         action: @escaping () -> Void) {
        self.init(art: art, symbol: symbol, hue: hue, title: title, line: line, on: on, disabled: disabled, action: action) { EmptyView() }
    }
}

/// The ruler with an fg needle (the onboarding ruler's white needle vanishes on the light ground).
struct TDRuler: View {
    @Binding var value: Double
    let step: Double
    let range: ClosedRange<Double>
    let major: Int
    let a11yLabel: String
    let label: (Double) -> String
    var body: some View {
        RulerDial(value: $value, step: step, range: range, major: major, label: label)
            .overlay { Capsule().fill(VK.fg).frame(width: 2.5, height: 40).offset(y: -8).allowsHitTesting(false) }
            .accessibilityLabel(a11yLabel)
    }
}

/// A big number with its unit.
struct TDBigNumber: View {
    let value: String
    let unit: String
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(value).font(.system(size: 56, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(VK.ink).contentTransition(.numericText()).minimumScaleFactor(0.6).lineLimit(1)
            Text(unit).font(.body).foregroundStyle(VK.ink2)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// The night as a lit span on an evening-to-morning axis (20:00 → 10:00).
struct TDNightBar: View {
    let bed: Date
    let wake: Date
    var body: some View {
        let cal = Calendar.current
        func pos(_ d: Date) -> Double {
            let c = cal.dateComponents([.hour, .minute], from: d)
            var h = Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60
            if h < 12 { h += 24 }
            return min(1, max(0, (h - 20) / 14))
        }
        return VStack(spacing: 4) {
            GeometryReader { g in
                let a = pos(bed) * g.size.width, b = pos(wake) * g.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(VK.track)
                    Capsule().fill(LinearGradient(colors: [VK.alvas, VK.alvas2], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(b - a, 8)).offset(x: a)
                        .shadow(color: VK.alvas.opacity(0.6), radius: 5)
                }
            }
            .frame(height: 10)
            HStack {
                ForEach(["20", "23", "2", "5", "8", "10"], id: \.self) { t in
                    Text(t).font(.caption2.monospacedDigit()).foregroundStyle(VK.ink3)
                    if t != "10" { Spacer() }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The hue's text colour for a learned-base delta chip.
extension VK {
}
