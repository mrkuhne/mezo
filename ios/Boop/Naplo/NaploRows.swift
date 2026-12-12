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

    /// The day `days` away, never past today (the head's day arrows).
    static func shiftDays(_ day: String, by days: Int, today: String) -> String {
        min(shiftDays(day, by: days) ?? day, today)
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
        if VKLook.current.grafit { grafitStrip } else { classicStrip }
    }

    /// Graphite: the letter, the number and a state ring per day; the picked day on a soft tint.
    private var grafitStrip: some View {
        GRWeekStrip(days: days.enumerated().map { i, d in
                        GRWeekDay(id: i, letter: d.letter, number: "\(d.number).",
                                  label: d.accessibility(yes: markWords.yes, no: markWords.no), enabled: !d.isFuture)
                    },
                    selected: days.firstIndex { $0.isSelected },
                    onPick: { onPick(days[$0.id].id) }) { g in
            let d = days[g.id]
            VStack(spacing: 5) {
                GRStateMark(d.hasEntry ? .done : (d.isFuture ? .later : .open), size: 22)
                Circle().fill(d.isToday && !d.isSelected ? GR.forest : .clear).frame(width: 4, height: 4)
            }
        }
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

    private var classicStrip: some View {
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

/// One line: a tinted glyph, the title, the value and the accessory — Napló's manual and automatic rows alike.
struct NaploRow: View {
    let icon: String
    let hue: Color
    let title: String
    let value: String?
    var valueColor: Color = VK.ink2
    var accessory: NaploRowAccessory = .none
    var a11y: String? = nil
    /// The Graphite look: the row's engraved drawing (nil → the glyph in graphite ink).
    var art: String? = nil
    var onTap: (() -> Void)? = nil
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if VKLook.current.grafit { grafitRow } else { classicRow }
    }

    /// Graphite: no card — the drawing, the title with its value, the accessory, and a hairline under the row.
    private var grafitRow: some View {
        // a row the owner changes keeps its value under the title; a row that only shows puts it at the right
        let under: Bool = { switch accessory { case .stepper, .add: true; default: typeSize.isAccessibilitySize } }()
        let content = HStack(spacing: 14) {
            Group {
                if let art, GRArtStore.has(art) { GRArt(art) }
                else { Image(systemName: icon).font(.title3).foregroundStyle(GR.ink) }
            }
            .frame(width: 50, height: 46)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(ATType.display(17, .demi, relativeTo: .body)).foregroundStyle(GR.ink).lineLimit(3)
                    .minimumScaleFactor(0.65)
                if under { grValue(.subheadline) }
            }
            Spacer(minLength: 8)
            if !under { grValue(.body) }
            grAccessory.dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .padding(.vertical, 8)
        .frame(minHeight: 64)
        .overlay(alignment: .bottom) { GRRule() }

        return Group {
            if let onTap {
                Button(action: onTap) { content.contentShape(.rect) }.buttonStyle(GRPress())
            } else {
                content
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y ?? [title, value].compactMap { $0 }.joined(separator: ": "))
        .accessibilityAddTraits(onTap == nil ? [] : .isButton)
        .accessibilityActions { actions }
    }

    @ViewBuilder private func grValue(_ style: Font.TextStyle) -> some View {
        if let value {
            Text(value).font(.system(style)).monospacedDigit()
                .foregroundStyle(valueColor == VK.ink3 ? GR.ink2 : (valueColor == VK.ink2 ? (style == .body ? GR.ink : GR.ink2) : valueColor))
                .lineLimit(typeSize.isAccessibilitySize ? 3 : 1).minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.75)
                .contentTransition(.numericText())
        }
    }

    @ViewBuilder private var grAccessory: some View {
        switch accessory {
        case .stepper(let minus, let plus, _, _):
            HStack(spacing: 10) {
                grRound("minus", enabled: minus != nil) { minus?() }
                grRound("plus", enabled: true, action: plus)
            }
            .accessibilityHidden(true)
        case .add(let label, _, let action):
            Button(action: action) { GRCapsuleLabel(label, kind: .outline, size: .small) }
                .buttonStyle(GRPress())
                .accessibilityHidden(true)
        case .arrow:
            GRRowChevron()
        case .ring(let fraction):
            GRRing(value: fraction, tone: .forest, size: 30, line: 4)
        case .none:
            EmptyView()
        }
    }

    private func grRound(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.footnote.weight(.semibold))
                .foregroundStyle(enabled ? GR.ink : GR.ink3.opacity(0.5))
                .frame(width: 34, height: 34)
                .overlay { Circle().strokeBorder(enabled ? GR.ink3 : GR.rule, lineWidth: 1) }
                .frame(width: 40, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(GRPress())
        .disabled(!enabled)
    }

    @ViewBuilder private var classicRow: some View {
        let content = HStack(spacing: 12) {
            VKGlyphDisc(icon: icon, hue: hue, size: 34)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)   // the icon keeps its size; the words grow
                .accessibilityHidden(true)
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) { titleText; valueText }
                Spacer(minLength: 6)
            } else {
                titleText
                Spacer(minLength: 8)
                valueText
            }
            accessoryView.dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .padding(.leading, 14).padding(.trailing, 10)
        .frame(minHeight: 58)
        .background { VKCardBackground(radius: 18) }
        .vkTint(hue, at: .leading, strength: 0.13, radius: 18)   // §12.2: a list row wears its own hue

        Group {
            if let onTap {
                Button(action: onTap) { content.contentShape(.rect) }.buttonStyle(VKPressStyle())
            } else {
                content
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y ?? [title, value].compactMap { $0 }.joined(separator: ": "))
        .accessibilityAddTraits(onTap == nil ? [] : .isButton)
        .accessibilityActions { actions }
    }

    private var titleText: some View {
        Text(title).font(.body.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(3)
    }

    @ViewBuilder private var valueText: some View {
        if let value {
            Text(value).font(.subheadline).monospacedDigit().foregroundStyle(valueColor)
                .lineLimit(typeSize.isAccessibilitySize ? 3 : 1).minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.75)
                .contentTransition(.numericText())
        }
    }

    @ViewBuilder private var accessoryView: some View {
        switch accessory {
        case .stepper(let minus, let plus, _, _):
            HStack(spacing: 0) {
                smallButton("minus", enabled: minus != nil) { minus?() }
                Rectangle().fill(VK.hairline).frame(width: 1, height: 22)
                smallButton("plus", enabled: true, action: plus)
            }
            .background(VK.fg.opacity(0.07), in: .capsule)
            .accessibilityHidden(true)
        case .add(let label, _, let action):
            Button(action: action) {
                Text(label).font(.footnote.weight(.bold)).foregroundStyle(VK.ink)
                    .padding(.horizontal, 12).frame(minHeight: 36)
                    .background(VK.fg.opacity(0.10), in: .capsule)
            }
            .buttonStyle(VKPressStyle())
            .accessibilityHidden(true)
        case .arrow:
            Image(systemName: "arrow.right").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink3)
                .frame(width: 36, height: 36)
                .overlay(Circle().strokeBorder(VK.hairline, lineWidth: 1))
                .accessibilityHidden(true)
        case .ring(let fraction):
            ZStack {
                Circle().stroke(VK.track, lineWidth: 4)
                Circle().trim(from: 0, to: max(0, min(fraction, 1)))
                    .stroke(hue, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 26, height: 26).padding(5)
            .accessibilityHidden(true)
        case .none:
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

    private func smallButton(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.footnote.weight(.bold))
                .foregroundStyle(enabled ? VK.ink : VK.ink3.opacity(0.5))
                .frame(width: 40, height: 36)
                .contentShape(.rect)
        }
        .buttonStyle(VKPressStyle())
        .disabled(!enabled)
    }
}

/// „1,2 l" / „600 ml".
func naploWater(_ ml: Int) -> String {
    ml >= 1000 ? String(format: "%.1f l", Double(ml) / 1000).replacingOccurrences(of: ".", with: ",") : "\(ml) ml"
}

/// „8 000" in Hungarian grouping.
func naploGrouped(_ n: Int) -> String { n.formatted(.number.locale(Locale(identifier: "hu_HU"))) }
