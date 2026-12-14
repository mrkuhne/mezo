import SwiftUI
import BoopCore
import BoopDesign

// The Napló tab's week strip and one-line rows (owner feedback 2026-12-07 on S3, `mezo-r36n9.288.5`): the week's days
// on top to jump between, then the day's manual entries and the automatic numbers, one row each.

// MARK: - Week

/// One day of the Napló's week strip.
struct NaploWeekDay: Equatable, Identifiable {
    let id: String          // yyyy-MM-dd
    let letter: String      // „H", „K", „Sze" …
    let number: String      // „7"
    let isToday: Bool
    let isSelected: Bool
    let isFuture: Bool
    /// Something was written that day (a check-in, a journal line or the day's close).
    let hasEntry: Bool

    var accessibility: String { accessibility(yes: "Van bejegyzés.", no: "Nincs bejegyzés.") }

    /// The day read aloud with the strip's own words for a marked / unmarked day (Test: a weigh-in, `.349`).
    func accessibility(yes: String, no: String) -> String {
        var parts = ["\(letter) \(number)."]
        if isToday { parts.append("Ma.") }
        parts.append(isFuture ? "Még nem jött el." : (hasEntry ? yes : no))
        return parts.joined(separator: " ")
    }
}

enum NaploWeek {
    static let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]

    /// The Mon–Sun week of `selected` (today's week by default), with each day's mark.
    static func days(today: String, selected: String, hasEntry: (String) -> Bool) -> [NaploWeekDay] {
        let week = NaploDays.week(containing: selected)
        return NaploDays.days(from: week.from, to: week.to).enumerated().map { i, day in
            NaploWeekDay(id: day, letter: letters[min(i, 6)], number: String(Int(day.suffix(2)) ?? 0),
                         isToday: day == today, isSelected: day == selected, isFuture: day > today,
                         hasEntry: day <= today && hasEntry(day))
        }
    }

    /// The same weekday `weeks` weeks away, never past today (a later week lands on today).
    static func shift(_ day: String, weeks: Int, today: String) -> String {
        guard let moved = shiftDays(day, by: weeks * 7) else { return day }
        return min(moved, today)
    }

    private static func shiftDays(_ day: String, by: Int) -> String? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC") ?? .current
        let p = day.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, let d = cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2])),
              let s = cal.date(byAdding: .day, value: by, to: d) else { return nil }
        let c = cal.dateComponents([.year, .month, .day], from: s)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// A day has an entry when the phone's ledger holds a check-in, a non-empty journal line or the close.
    static func hasEntry(_ ledger: DayLedger) -> Bool {
        !ledger.checkIns.isEmpty || ledger.close != nil
            || ledger.journal.contains { !($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
}

struct NaploWeekStrip: View {
    let days: [NaploWeekDay]
    let onPick: (String) -> Void
    /// −1 = the week before, +1 = the week after (a swipe, or the VoiceOver actions).
    var onWeek: (Int) -> Void = { _ in }
    /// The mark's colour: Napló's gold by default, the Test tab passes its green (`.349`).
    var hue: VKHue = .terheles
    /// What VoiceOver says for a marked / unmarked day.
    var markWords: (yes: String, no: String) = ("Van bejegyzés.", "Nincs bejegyzés.")
    private var gold: VKHue { hue }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(days) { day in
                Button { onPick(day.id) } label: {
                    VStack(spacing: 8) {
                        Text(day.letter).font(.caption.weight(.semibold))
                            .foregroundStyle(day.isSelected ? VK.ink : VK.ink3)
                        Text(day.number).font(.subheadline.weight(.semibold)).monospacedDigit()
                            .foregroundStyle(day.isFuture ? VK.ink3 : (day.isSelected ? VK.ink : VK.ink2))
                        mark(day)
                        Color.clear.frame(width: 6, height: 6)   // the Edzés strip's sport-dot row: both strips the same height
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background {
                        if day.isSelected {
                            RoundedRectangle(cornerRadius: 18, style: .continuous).fill(VK.fg.opacity(0.12))
                                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(VK.fg.opacity(0.18), lineWidth: 1))
                        }
                    }
                    .overlay(alignment: .bottom) {
                        if day.isToday && !day.isSelected {
                            Capsule().fill(gold.light).frame(width: 14, height: 3)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(day.isFuture)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(day.accessibility(yes: markWords.yes, no: markWords.no))
                .accessibilityAddTraits(day.isSelected ? [.isButton, .isSelected] : .isButton)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 24).onEnded { g in
            guard abs(g.translation.width) > abs(g.translation.height), abs(g.translation.width) > 50 else { return }
            onWeek(g.translation.width > 0 ? -1 : 1)
        })
        .accessibilityElement(children: .contain)
        .accessibilityLabel("A hét napjai")
        .accessibilityActions {
            Button("Előző hét") { onWeek(-1) }
            if !days.contains(where: { $0.isToday || $0.isFuture }) { Button("Következő hét") { onWeek(1) } }
        }
    }

    @ViewBuilder private func mark(_ day: NaploWeekDay) -> some View {
        ZStack {
            if day.hasEntry {
                Circle().fill(LinearGradient(colors: [gold.light, gold.strong], startPoint: .top, endPoint: .bottom))
                    .shadow(color: gold.strong.opacity(0.6), radius: 7)
                Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(.black.opacity(0.75))
            } else {
                Circle().strokeBorder(VK.fg.opacity(day.isFuture ? 0.08 : 0.18), lineWidth: 2)
            }
        }
        .frame(width: 30, height: 30)
    }
}

// MARK: - Rows

/// What sits at a row's right end.
enum NaploRowAccessory {
    /// − and + buttons (minus hidden at zero).
    case stepper(minus: (() -> Void)?, plus: () -> Void, plusLabel: String, minusLabel: String)
    /// One + button with its own label („+2 dl").
    case add(String, a11y: String, () -> Void)
    /// The row opens something.
    case arrow
    /// A ring filled to a goal, 0…1.
    case ring(Double)
    case none
}

/// One pearl row (ATLAS Rosé): a medallion, the title with the value as its one line, the figure and the accessory on
/// the right — Napló's manual and automatic rows alike. `hue` is kept for the call sites; the medallions are pearl.
struct NaploRow: View {
    let icon: String
    let hue: Color
    let title: String
    let value: String?
    var valueColor: Color = RZ.ink2
    /// A direction glyph (arrow) beside the figure — colour never carries it alone.
    var valueSymbol: String? = nil
    var accessory: NaploRowAccessory = .none
    var a11y: String? = nil
    var onTap: (() -> Void)? = nil
    /// A number struck large on the right (minutes, a stress level) with its small unit.
    var figure: String? = nil
    var figureUnit: String? = nil
    @Environment(\.dynamicTypeSize) private var typeSize

    /// A stepper or an add button needs its own width: at accessibility sizes it moves under the row.
    private var controlUnder: Bool {
        guard typeSize.isAccessibilitySize else { return false }
        switch accessory { case .stepper, .add: return true; default: return false }
    }

    var body: some View {
        Group {
            if controlUnder {
                VStack(alignment: .leading, spacing: 8) {
                    row(trailing: false)
                    accessoryView.padding(.leading, 62)
                }
            } else {
                row(trailing: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y ?? [title, value].compactMap { $0 }.joined(separator: ": "))
        .accessibilityAddTraits(onTap == nil ? [] : .isButton)
        .accessibilityActions { actions }
    }

    @ViewBuilder private func row(trailing: Bool) -> some View {
        RZPillRow(symbol: icon, medal: .pearl, title: title, detail: value, action: onTap) {
            HStack(spacing: 8) {
                if let figure { RZValue(figure, unit: figureUnit, color: valueColor) }
                if let valueSymbol {
                    Image(systemName: valueSymbol).font(.footnote.weight(.bold)).foregroundStyle(valueColor).accessibilityHidden(true)
                }
                if trailing { accessoryView }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
    }

    @ViewBuilder private var accessoryView: some View {
        switch accessory {
        case .stepper(let minus, let plus, _, _):
            HStack(spacing: 6) {
                RZCircleButton("minus", label: "Levonás") { minus?() }.disabled(minus == nil).opacity(minus == nil ? 0.45 : 1)
                RZCircleButton("plus", label: "Hozzáadás", action: plus)
            }
            .accessibilityHidden(true)
        case .add(let label, _, let action):
            Button(action: action) {
                Text(label).font(.footnote.weight(.bold)).foregroundStyle(RZ.copperText)
                    .padding(.horizontal, 14).frame(minHeight: 44)
                    .background(RZ.well, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(RZPress())
            .accessibilityHidden(true)
        case .ring(let fraction):
            ZStack {
                Circle().stroke(RZ.well, lineWidth: 4)
                Circle().trim(from: 0, to: max(0, min(fraction, 1)))
                    .stroke(RZ.copper, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 28, height: 28).padding(4)
            .accessibilityHidden(true)
        case .arrow, .none:
            EmptyView()
        }
    }

    @ViewBuilder private var actions: some View {
        switch accessory {
        case .stepper(let minus, let plus, let plusLabel, let minusLabel):
            Button(plusLabel, action: plus)
            if let minus { Button(minusLabel, action: minus) }
        case .add(_, let a11y, let action):
            Button(a11y, action: action)
        default:
            EmptyView()
        }
    }
}

/// One accent stone of the manual strip (ATLAS Rosé): a deep teal / copper / peach jewel with its icon, name, value and
/// its own control (− / + or „+2 dl"). The stone fill is `RZJewelTile`'s, the controls and VoiceOver are `NaploRow`'s.
struct NaploStone: View {
    let icon: String
    let stone: RZJewelTile.Stone
    let title: String
    let value: String
    var valueColor: Color? = nil
    var accessory: NaploRowAccessory = .none
    var a11y: String
    /// A fill level 0…1 (water against its goal): the stone fills from the bottom like a glass.
    var level: Double? = nil
    private let shape = RoundedRectangle(cornerRadius: RZ.Radius.tile, style: .continuous)

    private var onLight: Bool { stone == .peach }
    private var ink: Color { onLight ? RZ.ink : RZ.onMetal }

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: RZMedal.line(icon)).font(.system(size: 22, weight: .regular))
                .foregroundStyle(onLight ? RZ.copperText : RZ.onMetal).frame(height: 26)
            Text(title).font(RZType.display(15, .semibold, relativeTo: .subheadline)).foregroundStyle(ink)
                .lineLimit(1).minimumScaleFactor(0.8)
            Text(value).font(RZType.display(17, .medium, relativeTo: .body)).foregroundStyle(valueColor ?? ink.opacity(0.92))
                .lineLimit(2).minimumScaleFactor(0.6).multilineTextAlignment(.center).monospacedDigit()
            Spacer(minLength: 0)
            controls
        }
        .padding(.horizontal, 8).padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 168)
        .background { face }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y)
        .accessibilityActions { actions }
    }

    @ViewBuilder private var controls: some View {
        switch accessory {
        case .stepper(let minus, let plus, _, _):
            HStack(spacing: 2) {
                stoneButton("minus", action: minus ?? {}).disabled(minus == nil).opacity(minus == nil ? 0.4 : 1)
                stoneButton("plus", action: plus)
            }
            .accessibilityHidden(true)
        case .add(let label, _, let action):
            Button(action: action) {
                Text(label).font(.footnote.weight(.bold)).foregroundStyle(RZ.cocoaSolid)
                    .padding(.horizontal, 16).frame(minHeight: 44)
                    .background(Capsule().fill(.white).shadow(color: .black.opacity(0.18), radius: 6, y: 3))
                    .contentShape(Capsule())
            }
            .buttonStyle(RZPress())
            .accessibilityHidden(true)
        default:
            Color.clear.frame(height: 44)
        }
    }

    private func stoneButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 15, weight: .bold)).foregroundStyle(RZ.cocoaSolid)
                .frame(width: 38, height: 38)
                .background(Circle().fill(.white).shadow(color: .black.opacity(0.18), radius: 5, y: 2))
                .frame(width: 44, height: 44).contentShape(Circle())
        }
        .buttonStyle(RZPress())
    }

    @ViewBuilder private var actions: some View {
        switch accessory {
        case .stepper(let minus, let plus, let plusLabel, let minusLabel):
            Button(plusLabel, action: plus)
            if let minus { Button(minusLabel, action: minus) }
        case .add(_, let a11y, let action):
            Button(a11y, action: action)
        default:
            EmptyView()
        }
    }

    private var face: some View {
        shape.fill(fill)
            .overlay(levelFill)
            .overlay(Ellipse().fill(LinearGradient(colors: [.white.opacity(0.26), .white.opacity(0)], startPoint: .top, endPoint: .bottom))
                .frame(height: 80).padding(.horizontal, 6).frame(maxHeight: .infinity, alignment: .top).clipShape(shape))
            .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom), lineWidth: 1.2))
            .shadow(color: RZ.glassShadow.opacity(1.2), radius: 14, x: 0, y: 8)
    }

    @ViewBuilder private var levelFill: some View {
        if let level {
            GeometryReader { geo in
                Rectangle().fill(LinearGradient(colors: [.white.opacity(0.30), .white.opacity(0.14)], startPoint: .top, endPoint: .bottom))
                    .frame(height: geo.size.height * max(0.04, min(1, level)))
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
            .clipShape(shape).allowsHitTesting(false)
        }
    }

    private var fill: AnyShapeStyle {
        switch stone {
        case .teal: AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x2F6878), Color(hex: 0x173A48)], startPoint: .topLeading, endPoint: .bottomTrailing))
        case .peach: AnyShapeStyle(LinearGradient(colors: [Color.vk(Color(hex: 0x6A4434), light: Color(hex: 0xFBE3D2)),
                                                           Color.vk(Color(hex: 0x4A2C21), light: Color(hex: 0xF2C4A8))], startPoint: .topLeading, endPoint: .bottomTrailing))
        case .cocoa: AnyShapeStyle(RZ.cocoa)
        default: AnyShapeStyle(RZ.metal)
        }
    }
}

/// „1,2 l" / „600 ml".
func naploWater(_ ml: Int) -> String {
    ml >= 1000 ? String(format: "%.1f l", Double(ml) / 1000).replacingOccurrences(of: ".", with: ",") : "\(ml) ml"
}

/// „8 000" in Hungarian grouping.
func naploGrouped(_ n: Int) -> String { n.formatted(.number.locale(Locale(identifier: "hu_HU"))) }
